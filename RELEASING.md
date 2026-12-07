# Releasing `setup-ruby-flash`

Every release **must** update both the specific version tag (`v2.X`) and the floating major version tag (`v2`). Skipping the floating tag leaves `uses: appraisal-rb/setup-ruby-flash@v2` consumers stuck on old releases and bugs.

## Release Checklist

1. Ensure `main` is up to date and CI is green:

   ```bash
   git checkout main
   git pull --rebase origin main
   ```

2. Update `CHANGELOG.md` and commit to `main` (if not already updated).

3. Create and push the version tag (replace `v2.X`):

   ```bash
   VERSION="v2.X"
   git tag -a "$VERSION" -m "Release $VERSION"
   git push origin "$VERSION"
   ```

4. **Move and force-push the floating major tag (`v2`)** to the exact same commit and update the `v2` GitHub Release description:

   ```bash
   git tag -fa v2 "$VERSION" -m "Evergreen major version 2 points to $VERSION"
   git push --force origin refs/tags/v2
   gh release edit v2 --notes "Evergreen major-version release pointer for $VERSION."
   ```

5. Publish the GitHub Release:

   ```bash
   gh release create "$VERSION" --title "Release $VERSION" --generate-notes
   ```

6. Verify both tags resolve to the same commit:

   ```bash
   git rev-list -n 1 v2
   git rev-list -n 1 "$VERSION"
   ```
