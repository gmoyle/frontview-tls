const assert = require("node:assert/strict");
const fs = require("node:fs");
const vm = require("node:vm");
const html = fs.readFileSync("community/header.html", "utf8");
const code = html.split('<script type="text/javascript">')[1].split("</script>")[0];
for (const [protocol, port, visible] of [
  ["https:", "8443", true], ["http:", "8443", false],
  ["https:", "", false], ["https:", "8444", false]
]) {
  let child;
  const cell = {style: {}, appendChild(item) { assert(!child); child = item; }};
  const document = {
    title: "ReadyNAS Frontview",
    querySelector: () => cell,
    getElementById: () => child,
    createElement: () => ({style: {}, setAttribute() {}})
  };
  for (let i = 0; i < 2; i++) vm.runInNewContext(code, {document, location: {protocol, port}});
  assert.equal(Boolean(child), visible);
  assert.equal(document.title.includes("Community Edition"), visible);
  if (child) assert.equal(child.href, "https://github.com/gmoyle/frontview-tls");
}
console.log("Header checks passed");
