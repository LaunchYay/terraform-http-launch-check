data "http" "page" {
  for_each = var.paths

  url                = "${local.site}${each.key}"
  request_headers    = local.headers
  request_timeout_ms = 20000

  retry {
    attempts     = 2
    min_delay_ms = 1000
  }
}

data "http" "robots" {
  url                = "${local.site}/robots.txt"
  request_headers    = local.headers
  request_timeout_ms = 20000
}

locals {
  site    = trimsuffix(var.url, "/")
  host    = lower(regex("^https?://([^/:]+)", local.site)[0])
  headers = merge({ "User-Agent" = "terraform-http-launch-check (+https://github.com/LaunchYay/terraform-http-launch-check)" }, var.request_headers)

  # What stands in a script, a style or a remark is read by nobody
  body = {
    for path, page in data.http.page : path =>
    replace(replace(replace(page.response_body, "/(?is)<script\\b.*?</script>/", " "), "/(?is)<style\\b.*?</style>/", " "), "/(?s)<!--.*?-->/", " ")
  }

  header = {
    for path, page in data.http.page : path =>
    { for name, value in page.response_headers : lower(name) => value }
  }

  # name or property => content, in lower case; the order of the two in the tag doesn't matter
  meta = {
    for path, body in local.body : path => {
      for pair in [
        for tag in regexall("(?is)<meta\\b[^>]*>", body) : {
          name    = lower(try(regex("(?is)\\s(?:name|property)\\s*=\\s*[\"']?([^\"'\\s>]+)", tag)[0], ""))
          content = trimspace(try(regex("(?is)\\scontent\\s*=\\s*\"([^\"]*)\"", tag)[0], regex("(?is)\\scontent\\s*=\\s*'([^']*)'", tag)[0], ""))
        }
      ] : pair.name => pair.content... if pair.name != ""
    }
  }

  title     = { for path, body in local.body : path => trimspace(try(regex("(?is)<title[^>]*>(.*?)</title>", body)[0], "")) }
  canonical = { for path, body in local.body : path => try(regex("(?is)\\shref\\s*=\\s*[\"']?([^\"'\\s>]+)", regex("(?is)<link\\b[^>]*\\srel\\s*=\\s*[\"']?canonical[^>]*>", body))[0], "") }
  addresses = { for path, body in local.body : path => distinct([for a in regexall("(?is)\\s(?:href|src|content)\\s*=\\s*[\"']?((?:https?:)?//[^\"'\\s>]+)", body) : a[0]]) }

  noindex = {
    for path, meta in local.meta : path => anytrue([
      for said in concat(try(meta["robots"], []), try(meta["googlebot"], []), [try(local.header[path]["x-robots-tag"], "")]) :
      can(regex("(?i)\\b(?:noindex|none)\\b", said))
    ])
  }

  seen = {
    for path, page in data.http.page : path => page.status_code != 200 ? ["answers ${page.status_code}"] : compact(concat(
      [
        local.title[path] == "" ? "no title" : "",
        can(regex("(?i)^(?:vite(?: app| \\+ [\\w+ ]+)?|create next app|react app|home(?: ?page)?|untitled(?: document)?|document|index)$", local.title[path])) ? "the title is still a default: ${local.title[path]}" : "",
        length(compact(try(local.meta[path]["description"], []))) == 0 ? "no description" : "",
        length(compact(try(local.meta[path]["og:image"], []))) == 0 ? "no og:image: a shared link has no picture" : "",
        length([for image in try(local.meta[path]["og:image"], []) : image if image != "" && !can(regex("(?i)^https?://", image))]) > 0 ? "og:image isn't a whole address" : "",
        contains(keys(local.meta[path]), "viewport") ? "" : "no viewport: a phone shows the page small",
        local.noindex[path] && !var.hidden ? "noindex: search engines leave this page out" : "",
        !local.noindex[path] && var.hidden ? "no noindex: search engines may show this test site" : "",
        can(regex("(?i)^https?://", local.canonical[path])) && lower(try(regex("(?i)^https?://([^/:?#]+)", local.canonical[path])[0], "")) != local.host ? "canonical names another host: ${local.canonical[path]}" : "",
        can(regex("(?i)lorem ipsum", local.body[path])) ? "lorem ipsum" : "",
      ],
      [for a in local.addresses[path] : "works on your own computer only: ${a}" if can(regex("(?i)^(?:https?:)?//(?:localhost|127\\.0\\.0\\.1|0\\.0\\.0\\.0|[\\w.-]+\\.(?:test|local|localhost))(?:[:/?#]|$)", a))],
      [for a in local.addresses[path] : "stands on a preview site: ${a}" if can(regex("(?i)^(?:https?:)?//[^/?#]*(?:\\.vercel\\.app|\\.netlify\\.app|\\.pages\\.dev|\\.ngrok(?:-free)?\\.app|\\.trycloudflare\\.com)", a)) && !can(regex("(?i)^(?:https?:)?//${replace(local.host, ".", "\\.")}(?:[:/?#]|$)", a))],
    ))
  }

  # The rules that hold for every crawler: from "User-agent: *" to the next group
  robots_rules  = data.http.robots.status_code == 200 ? try(regex("(?is)(?:^|\\n)[ \\t]*user-agent:[ \\t]*\\*[^\\n]*\\n(.*?)(?:\\n[ \\t]*user-agent:|$)", "${replace(data.http.robots.response_body, "\r", "")}\n")[0], "") : ""
  robots_closed = can(regex("(?i)(?:^|\\n)[ \\t]*disallow:[ \\t]*/[ \\t]*(?:#[^\\n]*)?(?:\\n|$)", local.robots_rules))

  all = merge(
    local.seen,
    { "/robots.txt" = local.robots_closed && !var.hidden ? ["Disallow: / keeps every search engine out"] : [] },
  )
  findings = {
    for path, found in local.all : path => [for f in found : f if !anytrue([for part in var.ignore : strcontains(f, part)])]
    if length([for f in found : f if !anytrue([for part in var.ignore : strcontains(f, part)])]) > 0
  }
  lines = flatten([for path, found in local.findings : [for f in found : "${path}: ${f}"]])
}

check "launch" {
  assert {
    condition     = length(local.lines) == 0
    error_message = "${local.site}\n${join("\n", local.lines)}"
  }
}
