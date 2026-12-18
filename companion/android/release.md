# Releasing Ferrata for Android

[Ferrata for Android](README.md) · [Releases](../../docs/development.md#releases)

How the phone app (`app.ferrata` on Google Play) is built, signed and uploaded to Play's closed testing by the release workflow, and the one-time setup it needs outside the repository (#242). Adapted from Sleevesight's (`wkusnierczyk/sleevesight`, `design/release.md`).

## Contents

- [The workflow](#the-workflow)
- [Versioning](#versioning)
- [Release notes](#release-notes)
- [One-time setup](#one-time-setup)
- [Refusals from Play](#refusals-from-play)
- [A lost or leaked upload key](#a-lost-or-leaked-upload-key)

## The workflow

A `v*` tag runs `.github/workflows/release.yml` ([Releases](../../docs/development.md#releases)). Beside the watch's jobs, it has two for the phone app, so that the build's dependencies never run where the token that reaches Play can be minted:

`phone app bundle` (the `android` job), in the `release` environment, after the version check:

1. works out the version from the tag ([Versioning](#versioning)), and stops on a tag it cannot read;
2. checks that the `UPLOAD_*` secrets of the `release` environment are set (the alias may be a repository variable instead, [step 2](#2-the-upload-key-and-the-secrets)), decodes the keystore into the runner's temporary directory, and opens it with the store password and the alias, so a wrong one is named before Gradle runs;
3. builds `./gradlew bundleRelease`, shrunk by R8, from a clean state (no Gradle cache, no build cache), with every download checked against `gradle/verification-metadata.xml` ([Dependency verification](README.md#dependency-verification)), with the four `FERRATA_UPLOAD_*` properties ([Signing](README.md#signing)) and `FERRATA_VERSION_NAME` and `FERRATA_VERSION_CODE`, all as `ORG_GRADLE_PROJECT_*` variables, so nothing secret is on a command line;
4. removes the key, whatever happened before;
5. checks that the bundle is signed (`tools/check-aab-signature.sh`: `jarsigner -verify`, whose output is read, since it passes an unsigned bundle, and one with entries added after signing, too), prints the signer's SHA-256, and, once the `UPLOAD_CERT_SHA256` variable is set, refuses any other signer;
6. keeps the bundle and the R8 mapping as `FerrataAndroid-<version>.aab` and `FerrataAndroid-<version>-mapping.txt`.

`draft release` attaches both to the draft GitHub release, beside the watch's `FerrataTime-<version>.iq`, and adds a line for them to the notes' list of bundles. It waits for both bundles: a release whose phone app build fails gets no draft at all, and the watch's bundle stays in that run's artifacts until a fixed tag (a new patch version).

One release runs at a time (the workflow's `concurrency` group `release`): a second tag pushed meanwhile waits, and never cancels the first.

`Google Play upload` (the `upload` job), in the `play` environment, after the draft release, with `id-token: write`, no secret and no Gradle. It waits for the owner's approval, the environment's required reviewer, before it starts; approve it once the draft release looks right:

7. checks out only `tools/check-aab-signature.sh`, `tools/check-play-environment.sh`, `tools/play-upload.sh` and `store/android/` of the tagged commit, so nothing the build ran can change what runs here;
8. stops at once, with a line in the run's summary, unless the variables `GCP_WORKLOAD_IDENTITY_PROVIDER` and `PLAY_SERVICE_ACCOUNT` are both set: until the owner has done the [Google side](#4-google-play-developer-api), the job is inert and the bundle is uploaded by hand from the draft release. With them set, it fails unless `UPLOAD_CERT_SHA256` is set too, and unless `tools/check-play-environment.sh` finds the `play` environment with a required reviewer and the tag rule `v*` alone, and active tag rulesets restricting the creation, update and deletion of `v*` tags ([step 1](#1-the-play-environment-and-the-tag-ruleset)); then it checks the signature again, on the bundle that goes to Play;
9. exchanges the job's GitHub OIDC token for a 15-minute access token to the Play Developer API (`google-github-actions/auth`, Workload Identity Federation): no Google key is stored anywhere;
10. uploads the bundle with `tools/play-upload.sh`, in one edit of the Play Developer API (`androidpublisher` v3): it uploads the bundle, checks that Play read the `versionCode` the tag gives, sets the track to a release named for the version (`0.3.1`, not Play's `301 (0.3.1)`) with its notes, and commits. A failure discards the edit, so nothing reaches the track.

The track is the variable `PLAY_TRACK`, `alpha` when unset: Play's closed testing track (*Test and release*, *Testing*, *Closed testing*, *Alpha*). The release's status is `PLAY_RELEASE_STATUS`, `completed` when unset, which rolls it out to the track's testers once Play has reviewed it, replacing the one before. Production is never uploaded by the workflow: `tools/play-upload.sh` refuses `production`, and any value that is not a track id, and a release is promoted to production in Play Console.

Both environments' only deployment rule admits `v*` tags, so neither job runs on any other ref. `release` holds the upload key and asks no approval, so a tag alone builds and signs; `play` holds nothing, and Google's condition (below) gives the Play token only to this workflow's job in it, from this repository, on a `v*` tag, so an upload also takes the owner's approval. `tools/check-play-environment.sh` runs from the tagged commit, which whoever pushes the tag also writes, so it guards against a setting left out or loosened, not against intent: the gates are GitHub's environment and the tag ruleset.

## Versioning

The tag gives both versions, so a release needs no commit to bump them (`tools/android-version.sh`):

- `versionName` is the tag without its `v`: `v0.3.1` gives `0.3.1`;
- `versionCode` is `major × 10 000 + minor × 100 + patch`: `0.3.0` gives `300`, `1.2.3` gives `10203`.

Play takes a bundle only with a `versionCode` higher than any before it. This one rises with the version and needs no counter, so releases go out in version order only (when two tags' upload jobs both wait for approval, approve the lower version first: Play would refuse it after the higher one), and minor and patch stay below 100 (the script refuses a tag that breaks this). A tag is never reused: when a bundle is refused, the next attempt is a new patch version. Every release carries a phone app bundle at the release's version, whether or not the phone app changed.

A build other than the release's, local or CI's, has `app/build.gradle.kts`'s defaults: `versionCode` 1, and as `versionName` the watch app's version, which it reads from `manifest.xml` (a debug build adds `-debug`: `<manifest version>-debug`, `0.5.0-debug` from 0.5.0). It follows the releases with nothing to bump; after a release that changes only the tooling, which leaves the manifest as it was, it is the version before it (#269).

## Release notes

Play shows a release's *What's New* to its testers. The upload job sends `store/android/whats-new-<version>.txt` when the tagged commit has it (plain text, English, at most 500 characters, Play's limit), and no notes otherwise. It is optional: a release with no phone app changes needs none. The same directory holds the store listing's texts and images and the answers for Play Console ([`play-console.md`](../../store/android/play-console.md)), which the workflow does not send: the listing is entered in Play Console. The version check, the workflow's first job, refuses a file over 500 characters (after the trailing white space the upload trims), before anything is built.

## One-time setup

None of this is in the repository, and none of it can be done from a pull request. The owner's, in this order: steps 1 and 2 before the first tag the workflow builds, step 3 with that tag, step 4 after it.

### 1. The `play` environment and the tag ruleset

Before the first tag, since GitHub creates an environment a workflow names but the repository lacks, unprotected, and runs the job at once (the upload job then refuses, by `tools/check-play-environment.sh`, but the environment would still be there unprotected). The `play` environment has the owner as required reviewer (user id `2981661`) and admits `v*` tags alone; it holds no secret and no variable (in the web interface: *Settings*, *Environments*, *New environment* `play`, then *Required reviewers*, and under *Deployment branches and tags*, *Selected branches and tags* with a tag rule `v*`):

```sh
gh api -X PUT repos/wkusnierczyk/garmin-ferrata-time/environments/play --input - <<'JSON'
{
  "reviewers": [{"type": "User", "id": 2981661}],
  "prevent_self_review": false,
  "deployment_branch_policy": {"protected_branches": false, "custom_branch_policies": true}
}
JSON
gh api -X POST repos/wkusnierczyk/garmin-ferrata-time/environments/play/deployment-branch-policies \
  -f name='v*' -f type=tag
```

`prevent_self_review` is off so that the owner may approve a run of a tag they pushed. Then a tag ruleset that lets only an administrator create, move or delete a `v*` tag (*Settings*, *Rules*, *Rulesets*, *New tag ruleset*; role 5 is the repository's *Admin* role):

```sh
gh api -X POST repos/wkusnierczyk/garmin-ferrata-time/rulesets --input - <<'JSON'
{
  "name": "Release tags by administrators",
  "target": "tag",
  "enforcement": "active",
  "conditions": {"ref_name": {"include": ["refs/tags/v*"], "exclude": []}},
  "rules": [{"type": "creation"}, {"type": "update"}, {"type": "deletion"}],
  "bypass_actors": [{"actor_type": "RepositoryRole", "actor_id": 5, "bypass_mode": "always"}]
}
JSON
```

With one account able to push, the ruleset changes nothing today; it is what keeps a collaborator, once there is one, from pushing a release tag. Check the whole setup as the upload job will:

```sh
tools/check-play-environment.sh wkusnierczyk/garmin-ferrata-time play   # ends "... are set up."
```

### 2. The upload key and the secrets

Done (2026-12-07): the `release` environment has `UPLOAD_KEYSTORE_BASE64` (the keystore, base64 on one line), `UPLOAD_STORE_PASSWORD`, `UPLOAD_KEY_ALIAS` and `UPLOAD_KEY_PASSWORD`, beside the watch's `DEVELOPER_KEY`.

The alias is no secret, and as a secret GitHub masks its every appearance in the run's log (an alias `upload` turns every "upload" in it into `***`). A repository variable `UPLOAD_KEY_ALIAS` wins over the secret, so move it there, typing the alias the secret holds:

```sh
gh variable set UPLOAD_KEY_ALIAS -R wkusnierczyk/garmin-ferrata-time --body '<the alias>'
gh secret delete UPLOAD_KEY_ALIAS --env release -R wkusnierczyk/garmin-ferrata-time
```

To set the secrets again, from where the keystore is:

```sh
base64 < ferrata-upload.jks | tr -d '\n' | gh secret set UPLOAD_KEYSTORE_BASE64 --env release -R wkusnierczyk/garmin-ferrata-time
gh secret set UPLOAD_STORE_PASSWORD --env release -R wkusnierczyk/garmin-ferrata-time   # asks for the value
gh secret set UPLOAD_KEY_PASSWORD --env release -R wkusnierczyk/garmin-ferrata-time
```

### 3. The first bundle, by hand

The Play Developer API cannot create an app or take a new app's first bundle, so the first one goes through Play Console:

1. Tag the release as usual ([Releases](../../docs/development.md#releases)). The upload job waits for approval; with the variables of step 4 not yet set, it skips once approved (or reject it). The draft release has `FerrataAndroid-<version>.aab`.
2. In Play Console, `app.ferrata`: *Test and release*, *Testing*, *Closed testing*, *Alpha* (or the closed track in use), *Create new release*. Keep *Use Google-generated key* for the app signing key (Play App Signing). Upload the `.aab` from the draft release, name the release for the version, and send it for review. The key that signed this first bundle becomes the app's upload key.
3. *Test and release*, *App integrity*, *App signing*: copy the *Upload key certificate*'s SHA-256 fingerprint; it must equal the `Signer SHA-256` the `phone app bundle` job printed in *Check the signature*. Record it as a repository variable (a certificate's fingerprint is public), so that every later run fails on a bundle signed with any other key; colons and case do not matter. The upload job refuses to upload without it:

   ```sh
   gh variable set UPLOAD_CERT_SHA256 -R wkusnierczyk/garmin-ferrata-time --body '<the SHA-256 fingerprint>'
   ```

### 4. Google Play Developer API

Every bundle after the first is uploaded by the upload job, acting as a Google service account. GitHub and Google trust each other through Workload Identity Federation: the job's OIDC token is exchanged for a short-lived access token. The account is granted to one principal, the token's subject (`sub`) for a job of this repository in the `play` environment, `repo:wkusnierczyk@2981661/garmin-ferrata-time@1465205055:environment:play`: the repository uses GitHub's immutable subject, with the owner's and the repository's ids, which a deleted and recreated repository of the same name would not have (`gh api repos/wkusnierczyk/garmin-ferrata-time/actions/oidc/customization/sub` shows `use_immutable_subject: true` and the prefix `repo:wkusnierczyk@2981661/garmin-ferrata-time@1465205055`). The provider's condition also requires the repository's id, the environment, a `v*` tag as the ref, and the release workflow at a `v*` tag as the run's workflow (`workflow_ref`), so no other workflow and no branch gets the token even in that environment. The condition reads `workflow_ref`, not `job_workflow_ref`: GitHub defines the latter for jobs that call a reusable workflow, and the upload job is defined in `release.yml` itself.

**A project of its own.** Ferrata's Google Cloud project is `ferrata-release` (number `822820595193`), set up on 2026-12-16, with no billing account. Besides three APIs (`androidpublisher`, `iamcredentials` and `sts`) it holds only the pool, the provider and the service account below, and the account has no role in the project. The setup is complete: from 0.4.0's tag on, the upload job uploads each bundle once the owner approves it. Sleevesight's project, `sleevesight-release`, could have held a pool and account of Ferrata's own too; Ferrata could never use Sleevesight's pool, provider or account: Sleevesight's account is granted to every identity in its pool whose environment is `release`, so a Ferrata provider in that pool would let Ferrata's release jobs act as an account that may release Sleevesight, and granting that account `app.ferrata` would let either repository release the other's app. A project of Ferrata's own keeps the two apart by name as well (owner, 2026-12-16).

As run, with `gcloud` signed in as the owner (Cloud Shell, [shell.cloud.google.com](https://shell.cloud.google.com), has it signed in already):

```sh
PROJECT=ferrata-release
gcloud projects create "$PROJECT" --name "Ferrata release"
PROJECT_NUMBER=$(gcloud projects describe "$PROJECT" --format 'value(projectNumber)')
ACCOUNT=ferrata-release@$PROJECT.iam.gserviceaccount.com

gcloud services enable androidpublisher.googleapis.com iamcredentials.googleapis.com sts.googleapis.com --project "$PROJECT"

gcloud iam service-accounts create ferrata-release --project "$PROJECT" --display-name "Ferrata release"

gcloud iam workload-identity-pools create ferrata-release --project "$PROJECT" --location global \
  --display-name "Ferrata release"
gcloud iam workload-identity-pools providers create-oidc ferrata --project "$PROJECT" --location global \
  --workload-identity-pool ferrata-release --display-name GitHub \
  --issuer-uri https://token.actions.githubusercontent.com \
  --attribute-mapping 'google.subject=assertion.sub' \
  --attribute-condition "assertion.repository_id == '1465205055' && assertion.environment == 'play' && assertion.ref.startsWith('refs/tags/v') && assertion.workflow_ref.startsWith('wkusnierczyk/garmin-ferrata-time/.github/workflows/release.yml@refs/tags/v')"

gcloud iam service-accounts add-iam-policy-binding "$ACCOUNT" --project "$PROJECT" \
  --role roles/iam.workloadIdentityUser \
  --member "principal://iam.googleapis.com/projects/$PROJECT_NUMBER/locations/global/workloadIdentityPools/ferrata-release/subject/repo:wkusnierczyk@2981661/garmin-ferrata-time@1465205055:environment:play"
```

The service account needs no role in the Cloud project; its rights are in Play Console. GitHub documents `workflow_ref` as `<owner>/<repo>/.github/workflows/<file>@<ref>` and does not say it changes with the immutable subject; if the first upload's *google-github-actions/auth* step is refused, compare the condition with the token's claims before loosening it.

**Play Console.** *Users and permissions* is on the developer account's home page, not inside an app: *Invite new users*, the account's address, `ferrata-release@ferrata-release.iam.gserviceaccount.com`, with no account permissions; *Add app*, Ferrata (`app.ferrata`) only, with three app permissions:

- *View app information (read-only)*, under *App access*: the base the other two need;
- *Release apps to testing tracks*, under *Releases*;
- *Manage testing tracks and edit tester lists*, under *Releases*.

Without the last two, the bundle upload and the track update go through and the edit's commit is refused with `403 PERMISSION_DENIED` ([Refusals from Play](#refusals-from-play)).

Nothing else: not *Admin*, not *Release to production, exclude devices, and use Play App Signing*, and not Sleevesight. A service account needs no acceptance. Invited on 2026-12-16 with *View app information* alone; the two under *Releases* added on 2026-12-17, when 0.4.0's upload was refused at its commit (#269).

**The variables**, of the repository, set from the owner's machine with `gh` (Cloud Shell has no signed-in `gh`) on 2026-12-16; in another project, its number comes from `gcloud projects describe <project> --format 'value(projectNumber)'`. They are public: neither grants anything outside the condition above. Set them last: only once step 1's environment and ruleset exist and the first bundle is in Play (step 3), with `UPLOAD_CERT_SHA256` set, since the upload job starts uploading, after its approval, the moment both are set:

```sh
gh variable set GCP_WORKLOAD_IDENTITY_PROVIDER -R wkusnierczyk/garmin-ferrata-time \
  --body "projects/822820595193/locations/global/workloadIdentityPools/ferrata-release/providers/ferrata"
gh variable set PLAY_SERVICE_ACCOUNT -R wkusnierczyk/garmin-ferrata-time \
  --body "ferrata-release@ferrata-release.iam.gserviceaccount.com"
gh variable list -R wkusnierczyk/garmin-ferrata-time
```

Optional ones, unset by default, of the repository too: `PLAY_TRACK` (the track's id; `alpha` when unset; never `production`) and `PLAY_RELEASE_STATUS`, only for an app Play still lists as a draft ([Refusals from Play](#refusals-from-play)). Neither is set (2026-12-17).

## Refusals from Play

At the track update or the commit, Play may refuse with:

- *Only releases with status draft may be created on draft app*: Play still treats the app as a draft, which it may do until a release has been reviewed. Set `PLAY_RELEASE_STATUS` to `draft` (`gh variable set PLAY_RELEASE_STATUS -R wkusnierczyk/garmin-ferrata-time --body draft`) and re-run the upload job: the release is left, named and with its notes, as a draft in Play Console, to roll out there. Delete the variable once Play no longer lists the app as a draft (`gh variable delete PLAY_RELEASE_STATUS -R wkusnierczyk/garmin-ferrata-time`), so that each upload completes, to the track's testers, by itself. Ferrata's first automated upload, 0.4.0's, met this; the variable was set for it, and deleted on 2026-12-17, once Play Console listed the app in closed testing (#269).
- `403 PERMISSION_DENIED`, *The caller does not have permission*, at the edit's commit, after the bundle upload and the track update have gone through: the service account lacks the app permissions *Release apps to testing tracks* and *Manage testing tracks and edit tester lists* ([step 4](#4-google-play-developer-api), *Play Console*). Tick both for `app.ferrata` in *Users and permissions* and re-run the upload job; it takes effect at once. 0.4.0's upload met this too (#269).
- *Changes cannot be sent for review automatically* (`changesNotSentForReview`): Play has rejected an earlier change, and until it is fixed, changes go for review only from Play Console. The run has discarded its edit; upload the bundle from the draft release by hand, as in step 3, and send it for review there.

A version code Play has seen (a re-run after a successful upload) is refused too: the next attempt is a new patch version.

## A lost or leaked upload key

The app signing key stays with Google, so the upload key can be replaced: generate a new one, export its certificate (`keytool -export -rfc -keystore <new keystore> -alias upload -file upload_certificate.pem`), and request the reset in Play Console (*App integrity*, *App signing*, *Request upload key reset*). A leaked key's secrets are deleted at once (`gh secret delete <name> --env release -R wkusnierczyk/garmin-ferrata-time`), so no run signs with it while the reset is pending. Once Play has accepted the new key, set the four secrets again and `UPLOAD_CERT_SHA256` to the new certificate's fingerprint.
