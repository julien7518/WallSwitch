import { defineConfig } from "vite";

export default defineConfig({
  base: "/WallSwitch/",
  build: {
    target: "es2022",
    cssMinify: true,
    modulePreload: {
      polyfill: false,
    },
    assetsInlineLimit: 4096,
  },
});
