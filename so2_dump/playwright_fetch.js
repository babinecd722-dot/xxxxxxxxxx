const { chromium } = require("playwright");

const contentId = process.argv[2] || "05XbvwUX";

(async () => {
  const browser = await chromium.launch({ headless: true });
  const context = await browser.newContext({
    userAgent:
      "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36",
    locale: "en-US",
  });
  const page = await context.newPage();

  const hits = [];
  const requests = [];
  page.on("request", (req) => {
    const url = req.url();
    if (url.includes("api.gofile.io/contents/")) {
      requests.push({ url, headers: req.headers() });
    }
  });
  page.on("response", async (res) => {
    const url = res.url();
    if (url.includes("api.gofile.io")) {
      let body = "";
      try {
        body = await res.text();
      } catch {
        body = "<unreadable>";
      }
      hits.push({ url, status: res.status(), body: body.slice(0, 8000) });
    }
  });

  await page.goto(`https://gofile.io/d/${contentId}`, {
    waitUntil: "networkidle",
    timeout: 120000,
  });
  await page.waitForTimeout(5000);

  const title = await page.title();
  const text = (await page.locator("body").innerText()).slice(0, 4000);
  console.log(
    JSON.stringify({ title, textPreview: text, contentsRequests: requests, api: hits }, null, 2),
  );
  await browser.close();
})();