#!/usr/bin/env python3
"""Generate Blox.xcodeproj, the shared scheme, and workspace metadata.

The project uses classic PBX groups with explicit file references so it opens
cleanly in Xcode 15+ without XcodeGen. Re-run after adding or removing Swift
files. IDs are deterministic, so regenerating produces stable diffs.
"""
from __future__ import annotations

import hashlib
import os

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PROJECT_NAME = "Blox"
BUNDLE_ID = "xyz.justsal.Blox"
DEPLOYMENT_TARGET = "17.0"
SWIFT_VERSION = "5.0"

GROUPS = ["App", "Design", "Models", "Services", "Views"]
FONTS = [
    "BuilderSans-Regular.otf",
    "BuilderSans-Medium.otf",
    "BuilderSans-Bold.otf",
    "BuilderSans-ExtraBold.otf",
    "BuilderIcons-Regular.ttf",
    "BuilderIcons-Filled.ttf",
]


def oid(*parts: str) -> str:
    return hashlib.md5("|".join(parts).encode("utf-8")).hexdigest()[:24].upper()


def swift_files() -> list[tuple[str, str]]:
    """(group, filename) for every Swift source, sorted by group then name."""
    result: list[tuple[str, str]] = []
    for group in GROUPS:
        directory = os.path.join(ROOT, "Blox", group)
        for name in sorted(os.listdir(directory)):
            if name.endswith(".swift"):
                result.append((group, name))
    return result


def q(value: str) -> str:
    return f'"{value}"'


def settings_block(settings: dict[str, object], indent: str = "\t\t\t\t") -> str:
    lines: list[str] = []
    for key in sorted(settings):
        value = settings[key]
        if isinstance(value, list):
            lines.append(f"{indent}{key} = (")
            for item in value:
                lines.append(f"{indent}\t{q(str(item))},")
            lines.append(f"{indent});")
        elif isinstance(value, bool):
            lines.append(f"{indent}{key} = {'YES' if value else 'NO'};")
        else:
            lines.append(f"{indent}{key} = {q(str(value))};")
    return "\n".join(lines)


def main() -> None:
    sources = swift_files()
    assert sources, "no Swift files found"

    # --- Stable object IDs -------------------------------------------------
    product_ref = oid("ref", "product", "Blox.app")
    blox_group = oid("group", "Blox")
    resources_group = oid("group", "Blox/Resources")
    config_group = oid("group", "Config")
    products_group = oid("group", "Products")
    main_group = oid("group", "Main")
    target_id = oid("target", PROJECT_NAME)
    project_id = oid("project", PROJECT_NAME)
    sources_phase = oid("phase", "sources")
    frameworks_phase = oid("phase", "frameworks")
    resources_phase = oid("phase", "resources")
    project_list = oid("configlist", "project")
    target_list = oid("configlist", "target")
    project_debug = oid("config", "project", "Debug")
    project_release = oid("config", "project", "Release")
    target_debug = oid("config", "target", "Debug")
    target_release = oid("config", "target", "Release")

    # --- File references ---------------------------------------------------
    file_refs: list[str] = []
    build_files: list[str] = []
    source_entries: list[tuple[str, str, str]] = []  # (fileRef, buildFile, filename)
    resource_entries: list[tuple[str, str, str]] = []

    for group, name in sources:
        rel = f"{group}/{name}"
        ref = oid("ref", rel)
        build = oid("build", rel)
        file_refs.append(
            f"\t\t{ref} /* {name} */ = {{isa = PBXFileReference; "
            f"lastKnownFileType = sourcecode.swift; path = {name}; sourceTree = \"<group>\"; }};"
        )
        build_files.append(
            f"\t\t{build} /* {name} in Sources */ = {{isa = PBXBuildFile; fileRef = {ref} /* {name} */; }};"
        )
        source_entries.append((ref, build, name))

    assets_ref = oid("ref", "Resources/Assets.xcassets")
    assets_build = oid("build", "Resources/Assets.xcassets")
    file_refs.append(
        f"\t\t{assets_ref} /* Assets.xcassets */ = {{isa = PBXFileReference; "
        f"lastKnownFileType = folder.assetcatalog; path = Assets.xcassets; sourceTree = \"<group>\"; }};"
    )
    build_files.append(
        f"\t\t{assets_build} /* Assets.xcassets in Resources */ = {{isa = PBXBuildFile; "
        f"fileRef = {assets_ref} /* Assets.xcassets */; }};"
    )
    resource_entries.append((assets_ref, assets_build, "Assets.xcassets"))

    font_refs: list[tuple[str, str, str]] = []
    for name in FONTS:
        rel = f"Resources/{name}"
        ref = oid("ref", rel)
        build = oid("build", rel)
        file_refs.append(
            f"\t\t{ref} /* {name} */ = {{isa = PBXFileReference; "
            f"lastKnownFileType = file; path = {name}; sourceTree = \"<group>\"; }};"
        )
        build_files.append(
            f"\t\t{build} /* {name} in Resources */ = {{isa = PBXBuildFile; fileRef = {ref} /* {name} */; }};"
        )
        font_refs.append((ref, build, name))
        resource_entries.append((ref, build, name))

    info_ref = oid("ref", "Config/Info.plist")
    file_refs.append(
        f"\t\t{info_ref} /* Info.plist */ = {{isa = PBXFileReference; "
        f"lastKnownFileType = text.plist.xml; path = Info.plist; sourceTree = \"<group>\"; }};"
    )

    file_refs.append(
        f"\t\t{product_ref} /* Blox.app */ = {{isa = PBXFileReference; explicitFileType = wrapper.application; "
        f"includeInIndex = 0; path = Blox.app; sourceTree = BUILT_PRODUCTS_DIR; }};"
    )

    # --- Groups ------------------------------------------------------------
    swift_group_children: dict[str, list[str]] = {group: [] for group in GROUPS}
    for (group, _name), (ref, _build, entry_name) in zip(sources, source_entries):
        swift_group_children[group].append(f"\t\t\t\t{ref} /* {entry_name} */,")

    group_blocks: list[str] = []
    group_children: list[str] = []
    for group in GROUPS:
        gid = oid("group", f"Blox/{group}")
        children = "\n".join(swift_group_children[group])
        group_blocks.append(
            f"\t\t{gid} /* {group} */ = {{\n"
            f"\t\t\tisa = PBXGroup;\n"
            f"\t\t\tchildren = (\n{children}\n\t\t\t);\n"
            f"\t\t\tpath = {group};\n"
            f"\t\t\tsourceTree = \"<group>\";\n"
            f"\t\t}};"
        )
        group_children.append(f"\t\t\t\t{gid} /* {group} */,")

    resource_children = "\n".join(
        f"\t\t\t\t{ref} /* {name} */," for ref, _build, name in [resource_entries[0]] + font_refs
    )
    group_blocks.append(
        f"\t\t{resources_group} /* Resources */ = {{\n"
        f"\t\t\tisa = PBXGroup;\n"
        f"\t\t\tchildren = (\n{resource_children}\n\t\t\t);\n"
        f"\t\t\tpath = Resources;\n"
        f"\t\t\tsourceTree = \"<group>\";\n"
        f"\t\t}};"
    )
    group_children.append(f"\t\t\t\t{resources_group} /* Resources */,")

    group_blocks.append(
        f"\t\t{blox_group} /* Blox */ = {{\n"
        f"\t\t\tisa = PBXGroup;\n"
        f"\t\t\tchildren = (\n" + "\n".join(group_children) + "\n\t\t\t);\n"
        f"\t\t\tpath = Blox;\n"
        f"\t\t\tsourceTree = \"<group>\";\n"
        f"\t\t}};"
    )

    group_blocks.append(
        f"\t\t{config_group} /* Config */ = {{\n"
        f"\t\t\tisa = PBXGroup;\n"
        f"\t\t\tchildren = (\n\t\t\t\t{info_ref} /* Info.plist */,\n\t\t\t);\n"
        f"\t\t\tpath = Config;\n"
        f"\t\t\tsourceTree = \"<group>\";\n"
        f"\t\t}};"
    )

    group_blocks.append(
        f"\t\t{products_group} /* Products */ = {{\n"
        f"\t\t\tisa = PBXGroup;\n"
        f"\t\t\tchildren = (\n\t\t\t\t{product_ref} /* Blox.app */,\n\t\t\t);\n"
        f"\t\t\tname = Products;\n"
        f"\t\t\tsourceTree = \"<group>\";\n"
        f"\t\t}};"
    )

    group_blocks.append(
        f"\t\t{main_group} = {{\n"
        f"\t\t\tisa = PBXGroup;\n"
        f"\t\t\tchildren = (\n"
        f"\t\t\t\t{blox_group} /* Blox */,\n"
        f"\t\t\t\t{config_group} /* Config */,\n"
        f"\t\t\t\t{products_group} /* Products */,\n"
        f"\t\t\t);\n"
        f"\t\t\tsourceTree = \"<group>\";\n"
        f"\t\t}};"
    )

    # --- Build phases ------------------------------------------------------
    source_build_lines = "\n".join(
        f"\t\t\t\t{build} /* {name} in Sources */," for _ref, build, name in source_entries
    )
    resource_build_lines = "\n".join(
        f"\t\t\t\t{build} /* {name} in Resources */," for _ref, build, name in resource_entries
    )

    # --- Build configurations ---------------------------------------------
    shared_project_settings: dict[str, object] = {
        "ALWAYS_SEARCH_USER_PATHS": False,
        "CLANG_ANALYZER_NONNULL": True,
        "CLANG_ANALYZER_NUMBER_OBJECT_CONVERSION": "YES_AGGRESSIVE",
        "CLANG_CXX_LANGUAGE_STANDARD": "gnu++20",
        "CLANG_ENABLE_MODULES": True,
        "CLANG_ENABLE_OBJC_ARC": True,
        "CLANG_ENABLE_OBJC_WEAK": True,
        "CLANG_WARN_BLOCK_CAPTURE_AUTORELEASING": True,
        "CLANG_WARN_BOOL_CONVERSION": True,
        "CLANG_WARN_COMMA": True,
        "CLANG_WARN_CONSTANT_CONVERSION": True,
        "CLANG_WARN_DEPRECATED_OBJC_IMPLEMENTATIONS": True,
        "CLANG_WARN_DIRECT_OBJC_ISA_USAGE": "YES_ERROR",
        "CLANG_WARN_DOCUMENTATION_COMMENTS": True,
        "CLANG_WARN_EMPTY_BODY": True,
        "CLANG_WARN_ENUM_CONVERSION": True,
        "CLANG_WARN_INFINITE_RECURSION": True,
        "CLANG_WARN_INT_CONVERSION": True,
        "CLANG_WARN_NON_LITERAL_NULL_CONVERSION": True,
        "CLANG_WARN_OBJC_IMPLICIT_RETAIN_SELF": True,
        "CLANG_WARN_OBJC_LITERAL_CONVERSION": True,
        "CLANG_WARN_OBJC_ROOT_CLASS": "YES_ERROR",
        "CLANG_WARN_QUOTED_INCLUDE_IN_FRAMEWORK_HEADER": True,
        "CLANG_WARN_RANGE_LOOP_ANALYSIS": True,
        "CLANG_WARN_STRICT_PROTOTYPES": True,
        "CLANG_WARN_SUSPICIOUS_MOVE": True,
        "CLANG_WARN_UNGUARDED_AVAILABILITY": "YES_AGGRESSIVE",
        "CLANG_WARN_UNREACHABLE_CODE": True,
        "CLANG_WARN__DUPLICATE_METHOD_MATCH": True,
        "COPY_PHASE_STRIP": False,
        "ENABLE_STRICT_OBJC_MSGSEND": True,
        "ENABLE_USER_SCRIPT_SANDBOXING": True,
        "GCC_C_LANGUAGE_STANDARD": "gnu17",
        "GCC_NO_COMMON_BLOCKS": True,
        "GCC_WARN_64_TO_32_BIT_CONVERSION": True,
        "GCC_WARN_ABOUT_RETURN_TYPE": "YES_ERROR",
        "GCC_WARN_UNDECLARED_SELECTOR": True,
        "GCC_WARN_UNINITIALIZED_AUTOS": "YES_AGGRESSIVE",
        "GCC_WARN_UNUSED_FUNCTION": True,
        "GCC_WARN_UNUSED_VARIABLE": True,
        "IPHONEOS_DEPLOYMENT_TARGET": DEPLOYMENT_TARGET,
        "MTL_FAST_MATH": True,
        "SDKROOT": "iphoneos",
        "SWIFT_VERSION": SWIFT_VERSION,
    }

    project_debug_settings = dict(shared_project_settings)
    project_debug_settings.update(
        {
            "DEBUG_INFORMATION_FORMAT": "dwarf",
            "ENABLE_TESTABILITY": True,
            "GCC_DYNAMIC_NO_PIC": False,
            "GCC_OPTIMIZATION_LEVEL": "0",
            "GCC_PREPROCESSOR_DEFINITIONS": ["DEBUG=1", "$(inherited)"],
            "MTL_ENABLE_DEBUG_INFO": "INCLUDE_SOURCE",
            "ONLY_ACTIVE_ARCH": True,
            "SWIFT_ACTIVE_COMPILATION_CONDITIONS": "DEBUG",
            "SWIFT_OPTIMIZATION_LEVEL": "-Onone",
        }
    )

    project_release_settings = dict(shared_project_settings)
    project_release_settings.update(
        {
            "DEBUG_INFORMATION_FORMAT": "dwarf-with-dsym",
            "ENABLE_NS_ASSERTIONS": False,
            "SWIFT_COMPILATION_MODE": "wholemodule",
            "SWIFT_OPTIMIZATION_LEVEL": "-O",
            "VALIDATE_PRODUCT": True,
        }
    )

    target_common: dict[str, object] = {
        "ASSETCATALOG_COMPILER_APPICON_NAME": "AppIcon",
        "ASSETCATALOG_COMPILER_GLOBAL_ACCENT_COLOR_NAME": "AccentColor",
        "CODE_SIGN_STYLE": "Automatic",
        "CURRENT_PROJECT_VERSION": "105",
        "ENABLE_PREVIEWS": True,
        "GENERATE_INFOPLIST_FILE": False,
        "INFOPLIST_FILE": "Config/Info.plist",
        "IPHONEOS_DEPLOYMENT_TARGET": DEPLOYMENT_TARGET,
        "LD_RUNPATH_SEARCH_PATHS": ["$(inherited)", "@executable_path/Frameworks"],
        "MARKETING_VERSION": "0.1.0",
        "PRODUCT_BUNDLE_IDENTIFIER": BUNDLE_ID,
        "PRODUCT_NAME": "$(TARGET_NAME)",
        "SUPPORTED_PLATFORMS": "iphoneos iphonesimulator",
        "SWIFT_EMIT_LOC_STRINGS": True,
        "SWIFT_STRICT_CONCURRENCY": "minimal",
        "SWIFT_VERSION": SWIFT_VERSION,
        "TARGETED_DEVICE_FAMILY": "1",
    }

    target_debug_settings = dict(target_common)
    target_debug_settings["SWIFT_ACTIVE_COMPILATION_CONDITIONS"] = "DEBUG"

    target_release_settings = dict(target_common)

    config_blocks = []
    for cid, name, settings in [
        (project_debug, "Debug", project_debug_settings),
        (project_release, "Release", project_release_settings),
    ]:
        config_blocks.append(
            f"\t\t{cid} /* {name} */ = {{\n"
            f"\t\t\tisa = XCBuildConfiguration;\n"
            f"\t\t\tbuildSettings = {{\n{settings_block(settings)}\n\t\t\t}};\n"
            f"\t\t\tname = {name};\n"
            f"\t\t}};"
        )
    for cid, name, settings in [
        (target_debug, "Debug", target_debug_settings),
        (target_release, "Release", target_release_settings),
    ]:
        config_blocks.append(
            f"\t\t{cid} /* {name} */ = {{\n"
            f"\t\t\tisa = XCBuildConfiguration;\n"
            f"\t\t\tbuildSettings = {{\n{settings_block(settings)}\n\t\t\t}};\n"
            f"\t\t\tname = {name};\n"
            f"\t\t}};"
        )

    pbxproj = f"""// !$*UTF8*$!
{{
	archiveVersion = 1;
	classes = {{
	}};
	objectVersion = 56;
	objects = {{

/* Begin PBXBuildFile section */
{chr(10).join(build_files)}
/* End PBXBuildFile section */

/* Begin PBXFileReference section */
{chr(10).join(file_refs)}
/* End PBXFileReference section */

/* Begin PBXFrameworksBuildPhase section */
		{frameworks_phase} /* Frameworks */ = {{
			isa = PBXFrameworksBuildPhase;
			buildActionMask = 2147483647;
			files = (
			);
			runOnlyForDeploymentPostprocessing = 0;
		}};
/* End PBXFrameworksBuildPhase section */

/* Begin PBXGroup section */
{chr(10).join(group_blocks)}
/* End PBXGroup section */

/* Begin PBXNativeTarget section */
		{target_id} /* Blox */ = {{
			isa = PBXNativeTarget;
			buildConfigurationList = {target_list} /* Build configuration list for PBXNativeTarget "Blox" */;
			buildPhases = (
				{sources_phase} /* Sources */,
				{frameworks_phase} /* Frameworks */,
				{resources_phase} /* Resources */,
			);
			buildRules = (
			);
			dependencies = (
			);
			name = Blox;
			productName = Blox;
			productReference = {product_ref} /* Blox.app */;
			productType = "com.apple.product-type.application";
		}};
/* End PBXNativeTarget section */

/* Begin PBXProject section */
		{project_id} /* Project object */ = {{
			isa = PBXProject;
			attributes = {{
				BuildIndependentTargetsInParallel = 1;
				LastSwiftUpdateCheck = 1500;
				LastUpgradeCheck = 1500;
				TargetAttributes = {{
					{target_id} = {{
						CreatedOnToolsVersion = 15.0;
					}};
				}};
			}};
			buildConfigurationList = {project_list} /* Build configuration list for PBXProject "Blox" */;
			compatibilityVersion = "Xcode 14.0";
			developmentRegion = en;
			hasScannedForEncodings = 0;
			knownRegions = (
				en,
				Base,
			);
			mainGroup = {main_group};
			productRefGroup = {products_group} /* Products */;
			projectDirPath = "";
			projectRoot = "";
			targets = (
				{target_id} /* Blox */,
			);
		}};
/* End PBXProject section */

/* Begin PBXResourcesBuildPhase section */
		{resources_phase} /* Resources */ = {{
			isa = PBXResourcesBuildPhase;
			buildActionMask = 2147483647;
			files = (
{resource_build_lines}
			);
			runOnlyForDeploymentPostprocessing = 0;
		}};
/* End PBXResourcesBuildPhase section */

/* Begin PBXSourcesBuildPhase section */
		{sources_phase} /* Sources */ = {{
			isa = PBXSourcesBuildPhase;
			buildActionMask = 2147483647;
			files = (
{source_build_lines}
			);
			runOnlyForDeploymentPostprocessing = 0;
		}};
/* End PBXSourcesBuildPhase section */

/* Begin XCBuildConfiguration section */
{chr(10).join(config_blocks)}
/* End XCBuildConfiguration section */

/* Begin XCConfigurationList section */
		{project_list} /* Build configuration list for PBXProject "Blox" */ = {{
			isa = XCConfigurationList;
			buildConfigurations = (
				{project_debug} /* Debug */,
				{project_release} /* Release */,
			);
			defaultConfigurationIsVisible = 0;
			defaultConfigurationName = Release;
		}};
		{target_list} /* Build configuration list for PBXNativeTarget "Blox" */ = {{
			isa = XCConfigurationList;
			buildConfigurations = (
				{target_debug} /* Debug */,
				{target_release} /* Release */,
			);
			defaultConfigurationIsVisible = 0;
			defaultConfigurationName = Release;
		}};
/* End XCConfigurationList section */
	}};
	rootObject = {project_id} /* Project object */;
}}
"""

    project_dir = os.path.join(ROOT, "Blox.xcodeproj")
    os.makedirs(project_dir, exist_ok=True)
    with open(os.path.join(project_dir, "project.pbxproj"), "w", encoding="utf-8", newline="\n") as handle:
        handle.write(pbxproj)

    workspace_dir = os.path.join(project_dir, "project.xcworkspace")
    os.makedirs(workspace_dir, exist_ok=True)
    with open(os.path.join(workspace_dir, "contents.xcworkspacedata"), "w", encoding="utf-8", newline="\n") as handle:
        handle.write(
            '<?xml version="1.0" encoding="UTF-8"?>\n'
            '<Workspace version = "1.0">\n'
            '   <FileRef location = "self:">\n'
            '   </FileRef>\n'
            "</Workspace>\n"
        )

    scheme_dir = os.path.join(project_dir, "xcshareddata", "xcschemes")
    os.makedirs(scheme_dir, exist_ok=True)
    with open(os.path.join(scheme_dir, "Blox.xcscheme"), "w", encoding="utf-8", newline="\n") as handle:
        handle.write(
            f"""<?xml version="1.0" encoding="UTF-8"?>
<Scheme
   LastUpgradeVersion = "1500"
   version = "1.7">
   <BuildAction
      parallelizeBuildables = "YES"
      buildImplicitDependencies = "YES">
      <BuildActionEntries>
         <BuildActionEntry
            buildForTesting = "YES"
            buildForRunning = "YES"
            buildForProfiling = "YES"
            buildForArchiving = "YES"
            buildForAnalyzing = "YES">
            <BuildableReference
               BuildableIdentifier = "primary"
               BlueprintIdentifier = "{target_id}"
               BuildableName = "Blox.app"
               BlueprintName = "Blox"
               ReferencedContainer = "container:Blox.xcodeproj">
            </BuildableReference>
         </BuildActionEntry>
      </BuildActionEntries>
   </BuildAction>
   <TestAction
      buildConfiguration = "Debug"
      selectedDebuggerIdentifier = "Xcode.DebuggerFoundation.Debugger.LLDB"
      selectedLauncherIdentifier = "Xcode.DebuggerFoundation.Launcher.LLDB"
      shouldUseLaunchSchemeArgsEnv = "YES">
      <Testables>
      </Testables>
   </TestAction>
   <LaunchAction
      buildConfiguration = "Debug"
      selectedDebuggerIdentifier = "Xcode.DebuggerFoundation.Debugger.LLDB"
      selectedLauncherIdentifier = "Xcode.DebuggerFoundation.Launcher.LLDB"
      launchStyle = "0"
      useCustomWorkingDirectory = "NO"
      ignoresPersistentStateOnLaunch = "NO"
      debugDocumentVersioning = "YES"
      debugServiceExtension = "internal"
      allowLocationSimulation = "YES">
      <BuildableProductRunnable
         runnableDebuggingMode = "0">
         <BuildableReference
            BuildableIdentifier = "primary"
            BlueprintIdentifier = "{target_id}"
            BuildableName = "Blox.app"
            BlueprintName = "Blox"
            ReferencedContainer = "container:Blox.xcodeproj">
         </BuildableReference>
      </BuildableProductRunnable>
   </LaunchAction>
   <ProfileAction
      buildConfiguration = "Release"
      shouldUseLaunchSchemeArgsEnv = "YES"
      savedToolIdentifier = ""
      useCustomWorkingDirectory = "NO"
      debugDocumentVersioning = "YES">
      <BuildableProductRunnable
         runnableDebuggingMode = "0">
         <BuildableReference
            BuildableIdentifier = "primary"
            BlueprintIdentifier = "{target_id}"
            BuildableName = "Blox.app"
            BlueprintName = "Blox"
            ReferencedContainer = "container:Blox.xcodeproj">
         </BuildableReference>
      </BuildableProductRunnable>
   </ProfileAction>
   <AnalyzeAction
      buildConfiguration = "Debug">
   </AnalyzeAction>
   <ArchiveAction
      buildConfiguration = "Release"
      revealArchiveInOrganizer = "YES">
   </ArchiveAction>
</Scheme>
"""
        )

    print(f"Wrote {project_dir}")
    print(f"  {len(source_entries)} Swift sources, {len(resource_entries)} resources")


if __name__ == "__main__":
    main()
