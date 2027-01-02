document.addEventListener("DOMContentLoaded", () => {
  if (!location.pathname.startsWith("/dev/")) return;

  document.querySelectorAll('a[href^="https://r-loggit.org/articles"]').forEach((link) => {
    if (/^\/articles(?:\/|$)/.test(link.pathname)) {
      link.pathname = `/dev${link.pathname}`;
    }
  });
});
