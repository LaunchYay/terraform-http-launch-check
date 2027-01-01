# Reads a live site and only warns. With `strict = true` the run fails instead.
module "launch_check" {
  source = "../../"

  url   = "https://example.com"
  paths = ["/"]
}

output "findings" {
  value = module.launch_check.findings
}
