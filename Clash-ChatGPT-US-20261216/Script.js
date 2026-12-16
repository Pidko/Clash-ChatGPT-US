// Global Extend Script for Clash Verge Rev.
// Applied to every subscription, so deleting and re-importing a subscription
// does not remove the ChatGPT routing setup.

function main(config, profileName) {
  const name = "ChatGPT-US";
  const usPattern = /美国|🇺🇸|\bUSA?\b|\bUS\d+\b|United States|美西|美东|洛杉矶|旧金山|圣何塞|硅谷|西雅图|纽约|芝加哥|达拉斯|凤凰城|迈阿密|华盛顿/i;
  const usFilter = "(?i)(美国|🇺🇸|\\bUSA?\\b|\\bUS\\d+\\b|United States|美西|美东|洛杉矶|旧金山|圣何塞|硅谷|西雅图|纽约|芝加哥|达拉斯|凤凰城|迈阿密|华盛顿)";

  const allProxies = Array.isArray(config.proxies) ? config.proxies : [];
  const usNodes = allProxies
    .map((p) => p && p.name)
    .filter((n) => typeof n === "string" && usPattern.test(n));
  const providerNames = Object.keys(config["proxy-providers"] || {});
  const fallbackProxies = allProxies.map((p) => p && p.name).filter(Boolean);

  if (!Array.isArray(config["proxy-groups"])) config["proxy-groups"] = [];
  const groups = config["proxy-groups"];
  const oldGroupIndex = groups.findIndex((g) => g && g.name === name);
  if (oldGroupIndex >= 0) groups.splice(oldGroupIndex, 1);

  const group = {
    name: name,
    type: "url-test",
    url: "https://www.gstatic.com/generate_204",
    interval: 300,
    tolerance: 50,
    lazy: false,
  };

  if (usNodes.length > 0) {
    group.proxies = usNodes;
  } else if (providerNames.length > 0) {
    // Some subscriptions provide all nodes through proxy-providers.
    group.use = providerNames;
    group.filter = usFilter;
  } else {
    // Last-resort fallback so an unrecognized rename does not break the config.
    group.proxies = fallbackProxies.length ? fallbackProxies : ["DIRECT"];
  }
  groups.unshift(group);

  // Dedicated loopback inbound. Its proxy override takes precedence over
  // rules/global/direct mode and over node selections in the main groups.
  if (!Array.isArray(config.listeners)) config.listeners = [];
  const listeners = config.listeners;
  const inboundName = "chatgpt-us-in";
  const oldListenerIndex = listeners.findIndex((l) => l && l.name === inboundName);
  if (oldListenerIndex >= 0) listeners.splice(oldListenerIndex, 1);
  listeners.unshift({
    name: inboundName,
    type: "mixed",
    port: 7901,
    listen: "127.0.0.1",
    proxy: name,
  });

  // Fallback for rule mode (also covers TUN + rule mode). In global/direct
  // mode the dedicated listener + PAC path above is what keeps ChatGPT on US.
  if (!Array.isArray(config.rules)) config.rules = [];
  const prioritize = [
    "PROCESS-NAME,ChatGPT.exe," + name,
    "PROCESS-NAME,codex.exe," + name,
    "DOMAIN-SUFFIX,chatgpt.com," + name,
    "DOMAIN-SUFFIX,openai.com," + name,
    "DOMAIN-SUFFIX,oaistatic.com," + name,
    "DOMAIN-SUFFIX,oaiusercontent.com," + name,
  ];
  config.rules = prioritize.concat(
    config.rules.filter((r) => !prioritize.includes(r))
  );

  return config;
}
