# Windows 与 Android 导出

使用 Godot 4.3、对应版本的导出模板，以及 `gdextension/godot-cpp` 中的 4.3 绑定。战役数据随项目导出，游戏启动时会读取包内的 `data/runtime/dat.lib.orig`。

## 编译原生扩展

在 `SanGuoBaYe/gdextension` 运行。以 macOS 的 llvm-mingw 交叉编译为例，替换命令中的工具链目录。

```sh
python3 -m SCons platform=windows target=template_release arch=x86_64 \
    use_llvm=yes lto=none mingw_prefix=/path/to/llvm-mingw \
    build_profile="$PWD/build_profile.json" -j 8
```

在 Windows 上使用 MSVC 时，可省略 `use_llvm`、`lto` 和 `mingw_prefix`。Android 构建需要 SDK 下安装 NDK r27c（27.2.12479018）。顺序编译两种架构，Godot 绑定生成目录由二者共用。

```sh
for arch in arm64 arm32; do
    python3 -m SCons platform=android target=template_release arch="$arch" \
        ANDROID_HOME=/path/to/android-sdk ndk_version=27.2.12479018 \
        build_profile="$PWD/build_profile.json" -j 8 || exit
done
```

## 导出安装包

回到 `SanGuoBaYe`。Android 签名通过 Godot 的导出设置，或通过 `GODOT_ANDROID_KEYSTORE_RELEASE_PATH`、`GODOT_ANDROID_KEYSTORE_RELEASE_USER` 和 `GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD` 提供。编辑器设置还需填写 Java 17 和 Android SDK 的路径。

```sh
mkdir -p build/windows build/android
godot --headless --path . --import
godot --headless --path . --export-release "Windows Desktop" build/windows/SanGuoBaYe.exe
godot --headless --path . --export-release Android build/android/SanGuoBaYe.apk
```

Windows 的 EXE、PCK 和 DLL 放在同一文件夹。跨平台导出默认关闭依赖 rcedit 的 Windows 资源修改。Android 本地试玩可以用测试密钥签名，同一包名的后续覆盖安装需要使用相同密钥。
