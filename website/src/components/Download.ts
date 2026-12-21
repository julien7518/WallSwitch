interface ReleaseAsset {
  name: string;
  browser_download_url: string;
}

interface Release {
  tag_name: string;
  html_url: string;
  assets: ReleaseAsset[];
}

const RELEASE_API =
  "https://api.github.com/repos/julien7518/WallSwitch/releases/latest";

/**
 * Reads the latest stable release once and upgrades every download link.
 * Nothing on the page depends on the request succeeding.
 */
export function initDownload(): void {
  const versionLabels = document.querySelectorAll<HTMLElement>(
    "[data-release-version]",
  );
  const appVersion = document.querySelector<HTMLElement>("[data-app-version]");
  const downloadLabel = document.querySelector<HTMLElement>(
    "[data-download-label]",
  );
  const downloadLinks = document.querySelectorAll<HTMLAnchorElement>(
    "[data-download]",
  );
  const releasePageLinks = document.querySelectorAll<HTMLAnchorElement>(
    "[data-release-page]",
  );

  const signal =
    typeof AbortSignal.timeout === "function"
      ? AbortSignal.timeout(8000)
      : undefined;

  fetch(RELEASE_API, {
    headers: { Accept: "application/vnd.github+json" },
    ...(signal ? { signal } : {}),
  })
    .then((response) => {
      if (!response.ok) throw new Error(`GitHub API ${response.status}`);
      return response.json() as Promise<Release>;
    })
    .then((release) => {
      const dmg = release.assets.find(
        (asset) =>
          /\.dmg$/i.test(asset.name) && Boolean(asset.browser_download_url),
      );

      if (!dmg) throw new Error("No DMG asset in the latest release");

      const version = release.tag_name.replace(/^v/i, "");

      for (const label of versionLabels) {
        label.textContent = `v${version}`;
      }

      for (const link of downloadLinks) {
        link.href = dmg.browser_download_url;
      }

      for (const link of releasePageLinks) {
        link.href = release.html_url;
      }

      if (appVersion) {
        appVersion.textContent = `Version ${version}`;
        appVersion.hidden = false;
      }

      if (downloadLabel) downloadLabel.textContent = "Download DMG";
    })
    .catch(() => {
      if (downloadLabel) downloadLabel.textContent = "View latest release";
    });
}
