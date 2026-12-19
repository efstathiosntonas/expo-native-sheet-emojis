import {
  type ConfigPlugin,
  type ExportedConfig,
  type ModConfig,
  IOSConfig,
  withGradleProperties,
  withInfoPlist,
  withXcodeProject,
} from 'expo/config-plugins';
import * as fs from 'fs';
import * as path from 'path';

type EmojiSheetPluginProps = {
  searchLocales?: string[];
};

const packageRoot = fs.realpathSync(path.resolve(__dirname, '../..'));
const packageName = 'expo-native-sheet-emojis';
const legacyDir = `../node_modules/${packageName}/translations`;
// Previously persisted package paths can outlive a pnpm store version or a
// change in hoisting. Match only installs under an app ancestor's node_modules.
const installedDir =
  /^(?:\.\.\/)+node_modules\/(?:\.pnpm\/[^/]+\/node_modules\/)?expo-native-sheet-emojis\/translations$/;
const localeProperty = 'expoNativeSheetEmojis.searchLocales';
const localeInfoKey = 'ExpoNativeSheetEmojisSearchLocales';
const localeGroup = 'EmojiSheetTranslations';

type XcodeProject = Parameters<typeof IOSConfig.Target.getNativeTargets>[0];
type Reference = string | { value: string; comment?: string };
type ResourcesPhase = { files: Reference[] };
type Group = { name?: string; children: Reference[] };

function referenceId(reference: Reference) {
  return typeof reference === 'string' ? reference : reference.value;
}

// Node resolves pnpm links to a versioned store. Persist the nearest stable
// package path that actually resolves to this copy of the plugin.
function installedPackage(projectRoot: string) {
  for (let dir = projectRoot; ; dir = path.dirname(dir)) {
    const candidate = path.join(dir, 'node_modules', packageName);
    if (fs.existsSync(candidate) && fs.realpathSync(candidate) === packageRoot) return candidate;
    if (path.dirname(dir) === dir) return packageRoot;
  }
}

function resourcesPhase(project: XcodeProject, target: { buildPhases: Reference[] }) {
  const phases: Record<string, ResourcesPhase | string> =
    project.hash.project.objects.PBXResourcesBuildPhase ?? {};
  for (const reference of target.buildPhases) {
    const phase = phases[referenceId(reference)];
    if (phase && typeof phase !== 'string') return phase;
  }
}

function applicationResources(project: XcodeProject, projectName: string | undefined, required: boolean) {
  const apps = IOSConfig.Target.getNativeTargets(project).filter(([, target]) =>
    IOSConfig.Target.isTargetOfType(target, IOSConfig.Target.TargetType.APPLICATION)
  );
  const app =
    apps.find(([, target]) => IOSConfig.XcodeUtils.unquote(target.name) === projectName) ??
    (apps.length === 1 ? apps[0] : undefined);
  if (!app) {
    if (!required) return;
    throw new Error('[expo-native-sheet-emojis] Could not identify the application target.');
  }
  const phase = resourcesPhase(project, app[1]);
  if (!phase && required) {
    throw new Error('[expo-native-sheet-emojis] Application target has no resources phase.');
  }
  return phase;
}

function groupId(project: XcodeProject, name: string) {
  const groups: Record<string, Group | string> = project.hash.project.objects.PBXGroup;
  return Object.keys(groups).find((id) => {
    const group = groups[id];
    if (typeof group === 'string') return false;
    const label = group.name ?? groups[`${id}_comment`];
    return typeof label === 'string' && IOSConfig.XcodeUtils.unquote(label) === name;
  });
}

function addTranslation(project: XcodeProject, filepath: string) {
  let group = groupId(project, localeGroup);
  if (!group) {
    group = project.pbxCreateGroup(localeGroup, '""');
    project.addToPbxGroup(group, project.getFirstProject().firstProject.mainGroup);
  }
  return project.addFile(filepath, group, { sourceTree: 'SOURCE_ROOT' }).fileRef;
}

// A build file can appear in more than one phase, and several build files can
// share the same reference. Only prune the objects we actually unlinked.
function pruneResources(project: XcodeProject, staleBuilds: Set<string>) {
  if (!staleBuilds.size) return;
  const objects = project.hash.project.objects;
  for (const section of Object.keys(objects)) {
    if (!section.endsWith('BuildPhase')) continue;
    const phases: Record<string, ResourcesPhase | string> = objects[section];
    for (const phase of Object.values(phases)) {
      if (typeof phase === 'string') continue;
      for (const file of phase.files ?? []) staleBuilds.delete(referenceId(file));
    }
  }
  const builds = project.pbxBuildFileSection();
  const staleRefs = new Set<string>();
  for (const id of staleBuilds) {
    staleRefs.add(builds[id].fileRef);
    delete builds[id];
    delete builds[`${id}_comment`];
  }
  for (const build of Object.values(builds) as { fileRef?: string }[]) {
    if (build.fileRef) staleRefs.delete(build.fileRef);
  }
  const references = project.pbxFileReferenceSection();
  for (const id of staleRefs) {
    delete references[id];
    delete references[`${id}_comment`];
  }
  for (const group of Object.values(objects.PBXGroup) as (Group | string)[]) {
    if (typeof group !== 'string') {
      group.children = group.children.filter((child) => !staleRefs.has(referenceId(child)));
    }
  }
}

// The old plugin put the app-local package path in Resources on the first
// target, even when that target was an extension.
function legacyExtension(project: XcodeProject) {
  const first = project.getFirstProject().firstProject.targets[0];
  const target = first && project.pbxNativeTargetSection()[referenceId(first)];
  if (!target || !IOSConfig.Target.isTargetOfType(target, IOSConfig.Target.TargetType.EXTENSION))
    return;
  const resources = groupId(project, 'Resources');
  const phase = resourcesPhase(project, target);
  if (!resources || !phase) return;
  const group: Group = project.getPBXGroupByKey(resources);
  return { phase, refs: new Set(group.children.map(referenceId)) };
}

function reconcileResources(
  project: XcodeProject,
  projectName: string | undefined,
  requested: Set<string>,
  directories: Set<string>
) {
  const managed = new Map<string, string>();
  const references = project.pbxFileReferenceSection() ?? {};
  for (const id of Object.keys(references)) {
    const filepath = IOSConfig.XcodeUtils.unquote(references[id].path ?? '');
    const directory = path.posix.dirname(filepath);
    if (
      (directories.has(directory) || installedDir.test(directory)) &&
      /^[\w-]+\.json$/.test(path.posix.basename(filepath))
    ) {
      managed.set(id, filepath);
    }
  }
  if (!requested.size && !managed.size) return;

  const appPhase = applicationResources(project, projectName, requested.size > 0);
  const objects = project.hash.project.objects;
  objects.PBXFileReference ??= {};
  const builds = (objects.PBXBuildFile ??= {});
  const staleBuilds = new Set<string>();
  if (appPhase) {
    appPhase.files = appPhase.files.filter((file) => {
      const build = referenceId(file);
      const filepath = managed.get(builds[build]?.fileRef);
      if (!filepath || requested.delete(filepath)) return true;
      staleBuilds.add(build);
      return false;
    });
  }
  const legacy = legacyExtension(project);
  if (legacy) {
    legacy.phase.files = legacy.phase.files.filter((file) => {
      const build = referenceId(file);
      const ref = builds[build]?.fileRef;
      const filepath = managed.get(ref);
      if (!filepath || !legacy.refs.has(ref) || path.posix.dirname(filepath) !== legacyDir)
        return true;
      staleBuilds.add(build);
      return false;
    });
  }

  // Expo's group helper de-duplicates by basename. Link by exact path instead
  // so unrelated files can coexist and a moved or shared reference is reused.
  const byPath = new Map([...managed].map(([id, filepath]) => [filepath, id]));
  for (const filepath of requested) {
    if (!appPhase) break;
    const fileRef = byPath.get(filepath) ?? addTranslation(project, filepath);
    const basename = path.posix.basename(filepath);
    const uuid = project.generateUuid();
    project.addToPbxBuildFileSection({ fileRef, uuid, basename, group: 'Resources' });
    appPhase.files.push({ value: uuid, comment: `${basename} in Resources` });
  }
  pruneResources(project, staleBuilds);
}

function availableLocales() {
  const directory = path.join(packageRoot, 'translations');
  if (!fs.existsSync(directory)) return new Set<string>();
  return new Set(
    fs
      .readdirSync(directory)
      .filter((file) => file.endsWith('.json'))
      .map((file) => file.slice(0, -'.json'.length))
  );
}

// Expo composes mods in reverse. Register once per mod chain so an automatic
// registration never overwrites an explicit selection (including []).
const selections = new WeakMap<ModConfig, { locales: string[] }>();
const withEmojiSheet: ConfigPlugin<EmojiSheetPluginProps | void> = (
  config: ExportedConfig,
  props
) => {
  const mods = (config.mods ??= {});
  const existing = selections.get(mods);
  if (existing && props?.searchLocales === undefined) return config;
  const locales = [...new Set(props?.searchLocales ?? [])].filter((locale) => {
    if (/^[\w-]+$/.test(locale) && availableLocales().has(locale)) return true;
    console.warn(`[expo-native-sheet-emojis] Translation file not found for locale: ${locale}`);
    return false;
  });
  if (existing) {
    existing.locales = locales;
    return config;
  }
  const selection = { locales };
  selections.set(mods, selection);

  config = withXcodeProject(config, (config) => {
    const { platformProjectRoot, projectRoot, projectName } = config.modRequest;
    const directory = (root: string) =>
      path.relative(platformProjectRoot, path.join(root, 'translations')).split(path.sep).join('/');
    const installed = directory(installedPackage(projectRoot));
    const files = selection.locales.map((locale) => `${installed}/${locale}.json`);
    reconcileResources(
      config.modResults,
      projectName,
      new Set(files),
      new Set([installed, directory(packageRoot)])
    );
    return config;
  });

  config = withInfoPlist(config, (config) => {
    config.modResults[localeInfoKey] = [...selection.locales];
    return config;
  });

  return withGradleProperties(config, (config) => {
    config.modResults = config.modResults.filter(
      (entry) => entry.type !== 'property' || entry.key !== localeProperty
    );
    config.modResults.push({
      type: 'property',
      key: localeProperty,
      value: selection.locales.join(','),
    });
    return config;
  });
};

module.exports = withEmojiSheet;
