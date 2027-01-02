document.addEventListener("DOMContentLoaded", () => {
  if (!location.pathname.startsWith("/dev/")) return;

  document.querySelectorAll('a[href^="https://r-loggit.org/"]').forEach((link) => {
    if (/^\/(?:articles|reference)(?:\/|$)/.test(link.pathname)) {
      link.pathname = `/dev${link.pathname}`;
    }
  });
});
