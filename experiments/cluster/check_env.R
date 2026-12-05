# Fail rather than silently run against a different package environment.
lock <- jsonlite::fromJSON("renv.lock", simplifyVector = FALSE)
stopifnot(as.character(getRversion()) == lock$R$Version)
expected <- vapply(lock$Packages, function(p) p$Version, character(1))
actual <- vapply(names(expected), function(pkg) {
  tryCatch(as.character(packageVersion(pkg)), error = function(e) NA_character_)
}, character(1))
# Compare normalized R package versions.
expected <- as.character(package_version(expected))

bad <- is.na(actual) | actual != expected
if (any(bad)) {
  print(data.frame(package = names(expected)[bad], expected = expected[bad],
                   installed = actual[bad]), row.names = FALSE)
  stop("Run the Eden setup job before running simulations.")
}
stopifnot(packageVersion("gips") == "1.3.1",
          packageVersion("gipsDA") == "1.0.0")
cat("All", length(expected), "locked package versions verified.\n")
print(sessionInfo())
