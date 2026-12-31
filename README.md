## Sharecuts

Share/import shortcuts as files

## Build

Packages default to [roothide](https://github.com/roothide/Developer) (`iphoneos-arm64e`) and need [roothide/theos](https://github.com/roothide/theos):

```sh
make package FINALPACKAGE=1
```

GitHub Actions builds the `.deb` on every push; download it from the run's artifacts.
