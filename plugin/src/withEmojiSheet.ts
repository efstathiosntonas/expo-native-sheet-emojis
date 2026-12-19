import {
  type ConfigPlugin,
  IOSConfig,
  withGradleProperties,
  withXcodeProject,
} from 'expo/config-plugins';
import * as fs from 'fs';
import * as path from 'path';

type EmojiSheetPluginProps = {
  searchLocales?: string[];
};

const translationsDir = path.resolve(__dirname, '../../translations');
const localeProperty = 'expoNativeSheetEmojis.searchLocales';
const localeGroup = 'EmojiSheetTranslations';

type XcodeProject = Parameters<typeof IOSConfig.Target.getNativeTargets>[0];
type Reference = { value: string; comment?: string };
type ResourcesPhase = { files: Reference[] };

function applicationTarget(project: XcodeProject, projectName?: string) {
  const apps = IOSConfig.Target.getNativeTargets(project).filter(([, target]) =>
    IOSConfig.Target.isTargetOfType(target, IOSConfig.Target.TargetType.APPLICATION)
  );
  const app =
    apps.find(([, target]) => IOSConfig.XcodeUtils.unquote(target.name) === projectName) ??
    (apps.length === 1 ? apps[0] : undefined);
  if (!app) {
    throw new Error('[expo-native-sheet-emojis] Could not identify the application target.');
  }
  return app;
}

// node-xcode's removeResourceFile matches basenames and can remove a different
// target's file. Follow build-file and file-reference IDs to the exact paths.
function reconcileResources(
  project: XcodeProject,
  projectName: string | undefined,
  requested: Set<string>
) {
  const [targetUuid, target] = applicationTarget(project, projectName);
  const phases: Record<string, ResourcesPhase | string> =
    project.hash.project.objects.PBXResourcesBuildPhase;
  const phaseId = target.buildPhases.find(({ value }: Reference) => phases[value])?.value;
  const appPhase = phases[phaseId];
  if (!appPhase || typeof appPhase === 'string') {
    throw new Error('[expo-native-sheet-emojis] Application target has no resources phase.');
  }

  const references = project.pbxFileReferenceSection();
  const builds = project.pbxBuildFileSection();
  const managed = new Map<string, string>();
  // Older plugin versions added files to Resources, sometimes on an extension.
  for (const name of [localeGroup, 'Resources']) {
    const group = project.pbxGroupByName(name);
    if (!group) continue;
    for (const { value } of group.children) {
      const filePath = IOSConfig.XcodeUtils.unquote(references[value]?.path ?? '');
      const owned =
        name === localeGroup
          ? /(?:^|\/)translations\/[\w-]+\.json$/.test(filePath)
          : /^\.\.\/node_modules\/expo-native-sheet-emojis\/translations\/[\w-]+\.json$/.test(
              filePath
            );
      if (owned) managed.set(value, filePath);
    }
  }

  const staleBuilds = new Set<string>();
  for (const [id, phase] of Object.entries(phases)) {
    if (typeof phase === 'string') continue;
    phase.files = phase.files.filter(({ value }) => {
      const filePath = managed.get(builds[value]?.fileRef);
      if (!filePath) return true;
      if (id === phaseId && requested.delete(filePath)) return true;
      staleBuilds.add(value);
      return false;
    });
  }

  for (const { value } of appPhase.files) staleBuilds.delete(value);
  for (const id of staleBuilds) {
    delete builds[id];
    delete builds[`${id}_comment`];
  }
  for (const build of Object.values(builds) as { fileRef?: string }[]) {
    if (build.fileRef) managed.delete(build.fileRef);
  }
  for (const id of managed.keys()) {
    delete references[id];
    delete references[`${id}_comment`];
  }
  for (const name of [localeGroup, 'Resources']) {
    const group = project.pbxGroupByName(name);
    if (group)
      group.children = group.children.filter(({ value }: Reference) => !managed.has(value));
  }

  if (!requested.size) return;
  IOSConfig.XcodeUtils.ensureGroupRecursively(project, localeGroup);
  for (const filepath of requested) {
    IOSConfig.XcodeUtils.addFileToGroupAndLink({
      project,
      filepath,
      groupName: localeGroup,
      targetUuid,
      // Link by phase ID. node-xcode can fall back to the first phase when
      // matching by the optional "Resources" comment on a target.
      addFileToProject({ file }) {
        project.addToPbxFileReferenceSection(file);
        project.addToPbxBuildFileSection(file);
        appPhase.files.push({ value: file.uuid, comment: `${file.basename} in Resources` });
      },
    });
  }
}

const withEmojiSheet: ConfigPlugin<EmojiSheetPluginProps | void> = (config, props) => {
  const locales = [...new Set(props?.searchLocales ?? [])].filter((locale) => {
    if (/^[\w-]+$/.test(locale) && fs.existsSync(path.join(translationsDir, `${locale}.json`)))
      return true;
    console.warn(`[expo-native-sheet-emojis] Translation file not found for locale: ${locale}`);
    return false;
  });

  config = withXcodeProject(config, (config) => {
    const { platformProjectRoot, projectName } = config.modRequest;
    const files = locales.map((locale) =>
      path
        .relative(platformProjectRoot, path.join(translationsDir, `${locale}.json`))
        .split(path.sep)
        .join('/')
    );
    reconcileResources(config.modResults, projectName, new Set(files));
    return config;
  });

  return withGradleProperties(config, (config) => {
    config.modResults = config.modResults.filter(
      (entry) => entry.type !== 'property' || entry.key !== localeProperty
    );
    config.modResults.push({ type: 'property', key: localeProperty, value: locales.join(',') });
    return config;
  });
};

module.exports = withEmojiSheet;
