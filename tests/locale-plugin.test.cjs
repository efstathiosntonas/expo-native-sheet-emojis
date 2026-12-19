// Run after building the config plugin with yarn build:plugin.
const assert = require('node:assert/strict');
const path = require('node:path');
const test = require('node:test');
const { IOSConfig } = require('expo/config-plugins');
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

async function applyIOS(project, searchLocales) {
  const config = withEmojiSheet({}, { searchLocales });
  await config.mods.ios.xcodeproj({ modRequest, modResults: project });
}

function resources(project, target) {
  return project.pbxResourcesBuildPhaseObj(target).files.map(({ value }) => {
    const ref = project.pbxBuildFileSection()[value].fileRef;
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

test('iOS migrates an old extension resource and preserves unrelated files of the same name', async () => {
  const project = createProject();
  IOSConfig.XcodeUtils.ensureGroupRecursively(project, 'Resources');
  project.addResourceFile('Other/fr.json', { target: 'OtherApp' });
  project.addResourceFile('../node_modules/expo-native-sheet-emojis/translations/fr.json', {
    target: 'Extension',
  });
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
