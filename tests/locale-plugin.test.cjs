// Run after building the config plugin with yarn build:plugin.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const test = require('node:test');
const { IOSConfig, withPlugins } = require('expo/config-plugins');
const xcode = require('xcode');
const withEmojiSheet = require('../app.plugin.js');

const projectRoot = path.resolve(__dirname, 'workspace/apps/mobile');
const platformProjectRoot = path.join(projectRoot, 'ios');
const modRequest = { projectRoot, platformProjectRoot, projectName: 'Mobile' };

function createProject() {
  const project = xcode.project(path.join(platformProjectRoot, 'Mobile.xcodeproj/project.pbxproj'));
  const targets = ['Extension', 'OtherApp', 'Mobile'];
  const objects = {
    PBXProject: {
      project: { mainGroup: 'root', targets: targets.map((value) => ({ value })) },
    },
    PBXNativeTarget: {},
    PBXGroup: { root: { children: [] } },
    PBXResourcesBuildPhase: {},
    PBXBuildFile: {},
    PBXFileReference: {},
  };
  for (const name of targets) {
    const phase = name + 'Resources';
    objects.PBXNativeTarget[name] = {
      name,
      productType:
        name === 'Extension'
          ? '"com.apple.product-type.app-extension"'
          : '"com.apple.product-type.application"',
      buildPhases: [{ value: phase, comment: 'Resources' }],
    };
    objects.PBXResourcesBuildPhase[phase] = { files: [] };
    objects.PBXResourcesBuildPhase[phase + '_comment'] = 'Resources';
  }
  project.hash = { project: { objects } };
  return project;
}

async function applyIOS(project, searchLocales, request = modRequest) {
  const config = withEmojiSheet({}, { searchLocales });
  await config.mods.ios.xcodeproj({ modRequest: request, modResults: project });
}

const referenceId = (item) => (typeof item === 'string' ? item : item.value);

function resources(project, target) {
  const { PBXResourcesBuildPhase } = project.hash.project.objects;
  return PBXResourcesBuildPhase[target + 'Resources'].files.map((item) => {
    const ref = project.pbxBuildFileSection()[referenceId(item)].fileRef;
    return IOSConfig.XcodeUtils.unquote(project.pbxFileReferenceSection()[ref].path);
  });
}

test('iOS selects the named app and reconciles package paths outside the app workspace', async () => {
  const project = createProject();
  const locales = ['es', 'fr', 'es'];
  await applyIOS(project, locales);
  assert.deepEqual(resources(project, 'Extension'), []);
  assert.deepEqual(resources(project, 'OtherApp'), []);
  assert.deepEqual(
    resources(project, 'Mobile').map((file) => path.resolve(platformProjectRoot, file)),
    ['es', 'fr'].map((locale) => path.resolve(__dirname, '../translations', locale + '.json'))
  );

  const before = JSON.stringify(project.hash);
  await applyIOS(project, locales);
  assert.equal(JSON.stringify(project.hash), before);
  await applyIOS(project, ['es']);
  assert.deepEqual(
    resources(project, 'Mobile').map((file) => path.basename(file)),
    ['es.json']
  );
  await applyIOS(project, []);
  assert.deepEqual(resources(project, 'Mobile'), []);
  assert.deepEqual(Object.keys(project.pbxBuildFileSection()), []);
  assert.deepEqual(Object.keys(project.pbxFileReferenceSection()), []);
  assert.deepEqual(project.pbxGroupByName('EmojiSheetTranslations').children, []);
});

test('iOS selects the app phase even if Xcode omitted its Resources comment', async () => {
  const project = createProject();
  const objects = project.hash.project.objects;
  delete objects.PBXNativeTarget.Mobile.buildPhases[0].comment;
  await applyIOS(project, ['es']);
  assert.deepEqual(resources(project, 'Extension'), []);
  assert.equal(objects.PBXResourcesBuildPhase.MobileResources.files.length, 1);
});

test('iOS accepts bare IDs in every Xcode list and leaves other groups intact', async () => {
  const project = createProject();
  await applyIOS(project, ['es', 'fr']);
  const objects = project.hash.project.objects;
  const group = project.pbxGroupByName('EmojiSheetTranslations');
  const phase = objects.PBXResourcesBuildPhase.MobileResources;
  objects.PBXNativeTarget.Mobile.buildPhases = ['MobileResources'];
  objects.PBXGroup.root.children = objects.PBXGroup.root.children.map(referenceId);
  group.children = group.children.map(referenceId);
  phase.files = phase.files.map(referenceId);
  const firstBuild = phase.files[0];
  await applyIOS(project, ['es', 'ja']);
  assert.deepEqual(
    resources(project, 'Mobile').map((file) => path.basename(file)),
    ['es.json', 'ja.json']
  );
  assert.equal(phase.files[0], firstBuild);
  assert.equal(objects.PBXGroup.root.children.length, 1);
  assert.equal(group.children.length, 2);
  await applyIOS(project, []);
  assert.deepEqual(group.children, []);
  assert.deepEqual(Object.keys(objects.PBXBuildFile), []);
  assert.deepEqual(Object.keys(objects.PBXFileReference), []);
});

test('iOS only requires an identifiable application when there is work to do', async () => {
  const project = createProject();
  const request = { ...modRequest, projectName: 'Unmatched' };
  const before = JSON.stringify(project.hash);
  await applyIOS(project, undefined, request);
  await applyIOS(project, [], request);
  assert.equal(JSON.stringify(project.hash), before);
  await assert.rejects(applyIOS(project, ['fr'], request), /identify the application target/);
  delete project.hash.project.objects.PBXFileReference;
  delete project.hash.project.objects.PBXBuildFile;
  await applyIOS(project, undefined, request);
  assert.equal(project.pbxFileReferenceSection(), undefined);
  await applyIOS(project, ['fr']);
  assert.equal(resources(project, 'Mobile').length, 1);
});

test('automatic and explicit Expo registrations share a selection only within one config', async () => {
  const french = [withEmojiSheet, { searchLocales: ['fr'] }];
  const empty = [withEmojiSheet, { searchLocales: [] }];
  const configs = [
    [[withEmojiSheet, french], 'fr'],
    [[french, withEmojiSheet], 'fr'],
    [[withEmojiSheet, (config) => ({ ...config }), french], 'fr'],
    [[french, empty, withEmojiSheet], ''],
    [[withEmojiSheet], ''],
  ].map(([plugins, expected]) => [withPlugins({ _internal: { projectRoot } }, plugins), expected]);

  for (const [config, expected] of configs) {
    const project = createProject();
    await applyIOS(project, ['ja']);
    await config.mods.ios.xcodeproj({ modRequest, modResults: project });
    assert.deepEqual(
      resources(project, 'Mobile').map((file) => path.basename(file)),
      expected ? ['fr.json'] : []
    );
    const key = 'expoNativeSheetEmojis.searchLocales';
    const result = await config.mods.android.gradleProperties({
      modRequest,
      modResults: [{ type: 'property', key, value: 'ja' }],
    });
    assert.deepEqual(result.modResults, [{ type: 'property', key, value: expected }]);
  }
});

test('iOS preserves unrelated translations with the same basename in the plugin group', async () => {
  const project = createProject();
  IOSConfig.XcodeUtils.ensureGroupRecursively(project, 'EmojiSheetTranslations');
  IOSConfig.XcodeUtils.addResourceFileToGroup({
    project,
    groupName: 'EmojiSheetTranslations',
    filepath: 'Assets/translations/ja.json',
    targetUuid: 'OtherApp',
    isBuildFile: true,
  });
  await applyIOS(project, ['ja']);
  assert.deepEqual(resources(project, 'OtherApp'), ['Assets/translations/ja.json']);
  assert.deepEqual(resources(project, 'Mobile'), [
    path.relative(platformProjectRoot, path.resolve(__dirname, '../translations/ja.json')),
  ]);
  await applyIOS(project, []);
  assert.deepEqual(resources(project, 'OtherApp'), ['Assets/translations/ja.json']);
});

test('iOS keeps shared build files and reuses a reference from another app', async () => {
  const project = createProject();
  await applyIOS(project, ['fr', 'es']);
  const { PBXResourcesBuildPhase: phases, PBXBuildFile: builds } = project.hash.project.objects;
  const [fr, es] = phases.MobileResources.files;
  phases.OtherAppResources.files.push(fr.value, 'otherEs');
  builds.otherEs = { ...builds[es.value] };
  const shared = resources(project, 'Mobile');
  await applyIOS(project, []);
  assert.deepEqual(resources(project, 'OtherApp'), shared);
  assert.deepEqual(resources(project, 'Mobile'), []);
  assert.equal(builds[es.value], undefined);
  await applyIOS(project, ['fr', 'es']);
  assert.deepEqual(resources(project, 'OtherApp'), shared);
  assert.deepEqual(resources(project, 'Mobile'), shared);
  assert.equal(project.pbxGroupByName('EmojiSheetTranslations').children.length, 2);
});

test('iOS reconciles moved references independently of display group', async () => {
  const project = createProject();
  await applyIOS(project, ['fr']);
  const moved = IOSConfig.XcodeUtils.ensureGroupRecursively(project, 'Moved');
  const original = project.pbxGroupByName('EmojiSheetTranslations');
  moved.children.push(original.children.pop().value);
  const before = JSON.stringify(project.hash);
  await applyIOS(project, ['fr']);
  assert.equal(JSON.stringify(project.hash), before);
  await applyIOS(project, []);
  assert.deepEqual(moved.children, []);
  assert.deepEqual(Object.keys(project.pbxFileReferenceSection()), []);
});

test('iOS persists a matching hoisted link across upgrades and ignores different package copies', async (t) => {
  const workspace = fs.mkdtempSync(path.join(__dirname, 'locale-workspace-'));
  t.after(() => fs.rmSync(workspace, { recursive: true, force: true }));
  const root = path.join(workspace, 'apps/mobile');
  const ios = path.join(root, 'ios');
  const request = { projectRoot: root, platformProjectRoot: ios, projectName: 'Mobile' };
  const link = path.join(workspace, 'node_modules/expo-native-sheet-emojis');
  const localCopy = path.join(root, 'node_modules/expo-native-sheet-emojis');
  fs.mkdirSync(localCopy, { recursive: true });
  fs.mkdirSync(path.dirname(link));
  fs.symlinkSync(path.resolve(__dirname, '..'), link, 'dir');
  const project = createProject();
  IOSConfig.XcodeUtils.ensureGroupRecursively(project, 'EmojiSheetTranslations');
  IOSConfig.XcodeUtils.addResourceFileToGroup({
    project,
    groupName: 'EmojiSheetTranslations',
    filepath:
      '../../../node_modules/.pnpm/expo-native-sheet-emojis@1.0.0/node_modules/expo-native-sheet-emojis/translations/fr.json',
    targetUuid: 'Mobile',
    isBuildFile: true,
  });
  await applyIOS(project, ['fr'], request);
  assert.equal(resources(project, 'Mobile').length, 1);
  const [persisted] = resources(project, 'Mobile');
  assert.equal(persisted, path.relative(ios, path.join(link, 'translations/fr.json')));

  const upgraded = path.join(
    workspace,
    'node_modules/.pnpm/v2/node_modules/expo-native-sheet-emojis'
  );
  fs.mkdirSync(path.join(upgraded, 'translations'), { recursive: true });
  fs.writeFileSync(path.join(upgraded, 'translations/fr.json'), '{}');
  fs.unlinkSync(link);
  fs.symlinkSync(upgraded, link, 'dir');
  assert.equal(
    fs.realpathSync(path.resolve(ios, persisted)),
    path.join(upgraded, 'translations/fr.json')
  );

  const other = createProject();
  await applyIOS(other, ['fr'], request);
  assert.deepEqual(resources(other, 'Mobile'), [
    path.relative(ios, path.resolve(__dirname, '../translations/fr.json')),
  ]);
});

test('iOS migrates an old extension resource and preserves unrelated files of the same name', async () => {
  const project = createProject();
  IOSConfig.XcodeUtils.ensureGroupRecursively(project, 'Resources');
  project.addResourceFile('Other/fr.json', { target: 'OtherApp' });
  project.addResourceFile('../node_modules/expo-native-sheet-emojis/translations/fr.json', {
    target: 'Extension',
  });
  const { PBXProject, PBXNativeTarget } = project.hash.project.objects;
  PBXProject.project.targets = PBXProject.project.targets.map(referenceId);
  PBXNativeTarget.Extension.buildPhases = ['ExtensionResources'];
  const resourcesGroup = project.pbxGroupByName('Resources');
  resourcesGroup.children = resourcesGroup.children.map(referenceId);
  await applyIOS(project, ['fr']);
  assert.deepEqual(resources(project, 'Extension'), []);
  assert.deepEqual(resources(project, 'OtherApp'), ['Other/fr.json']);
  assert.equal(resources(project, 'Mobile').length, 1);
  await applyIOS(project, []);
  assert.deepEqual(resources(project, 'OtherApp'), ['Other/fr.json']);
  assert.deepEqual(resources(project, 'Mobile'), []);
  assert.equal(project.pbxGroupByName('Resources').children.length, 1);
});

test('Android records a single replaceable selection, including an explicit empty list', async () => {
  const comment = { type: 'comment', value: 'Keep me' };
  const key = 'expoNativeSheetEmojis.searchLocales';
  let entries = [comment, { type: 'property', key, value: 'ja' }];
  for (const [searchLocales, value] of [
    [['fr', 'es', 'fr'], 'fr,es'],
    [['es'], 'es'],
    [[], ''],
  ]) {
    const config = withEmojiSheet({}, { searchLocales });
    const result = await config.mods.android.gradleProperties({ modRequest, modResults: entries });
    entries = result.modResults;
    assert.deepEqual(entries, [comment, { type: 'property', key, value }]);
  }
});

test('locale validation is case-sensitive on every file system', async (t) => {
  const warn = t.mock.method(console, 'warn', () => {});
  const config = withEmojiSheet({}, { searchLocales: ['DE', 'es', 'de', 'Es'] });
  assert.deepEqual(
    warn.mock.calls.map((call) => call.arguments[0]),
    [
      '[expo-native-sheet-emojis] Translation file not found for locale: DE',
      '[expo-native-sheet-emojis] Translation file not found for locale: Es',
    ]
  );
  const key = 'expoNativeSheetEmojis.searchLocales';
  const gradle = await config.mods.android.gradleProperties({ modRequest, modResults: [] });
  assert.deepEqual(gradle.modResults, [{ type: 'property', key, value: 'es,de' }]);
  const plist = await config.mods.ios.infoPlist({ modRequest, modResults: {} });
  assert.deepEqual(plist.modResults, { ExpoNativeSheetEmojisSearchLocales: ['es', 'de'] });
  const project = createProject();
  await config.mods.ios.xcodeproj({ modRequest, modResults: project });
  assert.deepEqual(
    resources(project, 'Mobile').map((file) => path.basename(file)),
    ['es.json', 'de.json']
  );
});

test('iOS records the selected locales in Info.plist, replacing an earlier selection', async () => {
  for (const [props, expected] of [
    [undefined, []],
    [{}, []],
    [{ searchLocales: [] }, []],
    [{ searchLocales: ['ja', 'fr', 'ja'] }, ['ja', 'fr']],
  ]) {
    const config = withEmojiSheet({}, props);
    const result = await config.mods.ios.infoPlist({
      modRequest,
      modResults: { CFBundleName: 'Mobile', ExpoNativeSheetEmojisSearchLocales: ['de'] },
    });
    assert.deepEqual(result.modResults, {
      CFBundleName: 'Mobile',
      ExpoNativeSheetEmojisSearchLocales: expected,
    });
  }
});

test('iOS clearing a selection never fails when the application target is ambiguous', async () => {
  const project = createProject();
  await applyIOS(project, ['fr']);
  const request = { ...modRequest, projectName: 'Unmatched' };
  await applyIOS(project, undefined, request);
  await applyIOS(project, [], request);
  assert.equal(resources(project, 'Mobile').length, 1);
  await assert.rejects(applyIOS(project, ['es'], request), /identify the application target/);

  const objects = project.hash.project.objects;
  const phases = objects.PBXNativeTarget.Mobile.buildPhases;
  objects.PBXNativeTarget.Mobile.buildPhases = [];
  await applyIOS(project, []);
  await assert.rejects(applyIOS(project, ['es']), /has no resources phase/);
  objects.PBXNativeTarget.Mobile.buildPhases = phases;
  await applyIOS(project, []);
  assert.deepEqual(resources(project, 'Mobile'), []);
  assert.deepEqual(Object.keys(project.pbxFileReferenceSection()), []);
});
