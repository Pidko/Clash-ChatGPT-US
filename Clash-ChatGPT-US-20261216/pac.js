function FindProxyForURL(url, host) {
  host = host.toLowerCase();
  var openaiDomains = [
    "openai.com",
    "chatgpt.com",
    "oaistatic.com",
    "oaiusercontent.com",
    "openaiapi-site.azureedge.net",
    "openai.com.cdn.cloudflare.net"
  ];
  for (var i = 0; i < openaiDomains.length; i++) {
    var d = openaiDomains[i];
    if (host === d || dnsDomainIs(host, "." + d)) {
      return "PROXY 127.0.0.1:7901";
    }
  }
  if (host === "openai.auth0.com" || host === "openaicom.imgix.net") {
    return "PROXY 127.0.0.1:7901";
  }
  return "PROXY 127.0.0.1:%mixed-port%; SOCKS5 127.0.0.1:%mixed-port%; DIRECT;";
}
