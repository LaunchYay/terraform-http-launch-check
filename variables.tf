variable "url" {
  description = "Address of the site, such as https://example.com."
  type        = string

  validation {
    condition     = can(regex("^https?://[^/?#\\s]+$", trimsuffix(var.url, "/")))
    error_message = "Give the whole address without a path, such as https://example.com."
  }
}

variable "paths" {
  description = "Pages to read, each beginning with a slash."
  type        = set(string)
  default     = ["/"]

  validation {
    condition     = length(var.paths) > 0 && alltrue([for p in var.paths : startswith(p, "/")])
    error_message = "Give at least one page, and begin each with a slash."
  }
}

variable "hidden" {
  description = "True for a test site that search engines must leave out: then a missing noindex is the finding."
  type        = bool
  default     = false
}

variable "ignore" {
  description = "Parts of findings to leave out, such as \"no og:image\"."
  type        = set(string)
  default     = []
}

variable "strict" {
  description = "True: the run fails when there is a finding. False: it warns."
  type        = bool
  default     = false
}

variable "request_headers" {
  description = "Headers to send along, such as the password of a test site."
  type        = map(string)
  default     = {}
  sensitive   = true
}
