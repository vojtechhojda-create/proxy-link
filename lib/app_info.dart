/// Údaje o aplikaci. [kAppVersion] musí odpovídat `version:` v pubspec.yaml (hlídá to test/app_info_test.dart).
const String kAppVersion = '3.0.0';
const String kAuthor = 'Vojtěch Hojda';
const String kRepoOwner = 'vojtechhojda-create';
const String kRepoName = 'proxy-link';
const String kReleasesApi = 'https://api.github.com/repos/$kRepoOwner/$kRepoName/releases/latest';
const String kReleasesPagePrefix = 'https://github.com/$kRepoOwner/$kRepoName/releases';
const String kCatalogUrl = 'https://raw.githubusercontent.com/$kRepoOwner/$kRepoName/main/marketplace/catalog.json';
