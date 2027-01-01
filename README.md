# Launch check for OpenTofu and Terraform

Reads the pages of a site right after a deploy and names what a visitor, a chat app or a search engine would trip over. It creates nothing: two kinds of data source, a `check` block and two outputs.

```hcl
module "launch_check" {
  source = "LaunchYay/launch-check/http"

  url   = "https://example.com"
  paths = ["/", "/pricing"]

  depends_on = [aws_s3_object.site]
}
```

On Terraform, take it from GitHub: `source = "github.com/LaunchYay/terraform-http-launch-check?ref=v1.0.0"`.

```
Warning: Check block assertion failed

https://example.com
/: noindex: search engines leave this page out
/: works on your own computer only: http://localhost:5173/login
/pricing: answers 404
```

## What it names

- a page that doesn't answer 200
- a title that is missing or still `Vite App`, no description, no `og:image` or one that isn't a whole address, no viewport
- `noindex` in the page or in the `X-Robots-Tag` header, and `Disallow: /` for every crawler in robots.txt
- a canonical address on another host
- addresses that work on your own computer only, and those of a preview site (`.vercel.app`, `.netlify.app`, `.pages.dev`, a tunnel)
- lorem ipsum

What stands in a script, a style or a remark is skipped.

## A test site

With `hidden = true` it is the other way round: a page that search engines may show is the finding.

```hcl
module "staging_is_hidden" {
  source = "LaunchYay/launch-check/http"

  url    = "https://staging.example.com"
  hidden = true
  ignore = ["no og:image", "no description"]
}
```

## Inputs

| Name | What it is | Default |
| --- | --- | --- |
| `url` | Address of the site, without a path | |
| `paths` | Pages to read | `["/"]` |
| `hidden` | The site is one that search engines must leave out | `false` |
| `ignore` | Parts of findings to leave out | `[]` |
| `strict` | Fail the run instead of a warning | `false` |
| `request_headers` | Headers to send along, such as the password of a test site | `{}` |

## Outputs

| Name | What it is |
| --- | --- |
| `findings` | Per page what was found; pages where nothing was found aren't in it |
| `ready` | True when nothing was found |

## Good to know

- It reads the HTML that the server sends. What a script adds later isn't seen.
- The pages are read at every plan too. With `depends_on`, a plan that changes the site leaves the reading for the apply.
- OpenTofu or Terraform 1.7 and newer. The tests in `tests/` need no network, and OpenTofu 1.9: `tofu init && tofu test`.

Made by the [LaunchYay](https://launchyay.com) team, with the help of an AI agent. The same check for one page without any setup: [launchyay.com/check](https://launchyay.com/check).

MIT
