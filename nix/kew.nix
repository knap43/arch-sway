# kew with one patch (as pkgbuilds/kew-mbp on Arch): in the search, a view key
# that is a letter with a modifier (Shift+Z, X, C, V in our kewrc) switches the
# view instead of typing the letter. The search ignores case, so nothing is lost.
{ kew, fetchFromGitHub }:
kew.overrideAttrs (old: rec {
  version = "4.4.3";
  # kew's GitHub mirror (the same files): Codeberg is often unreachable
  src = fetchFromGitHub {
    owner = "ravachol";
    repo = "kew";
    rev = "v${version}";
    hash = "sha256-7lVbgr5nN2TcrB6Sj1swj1fdKwB2g5TXOBNDb+pcisw=";
  };
  patches = (old.patches or [ ]) ++ [ ../pkgbuilds/kew-mbp/search-view-keys.patch ];
})
