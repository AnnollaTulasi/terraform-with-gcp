# Bucket to store website

resource "google_storage_bucket" "website" {
    name = "demo-website-by-tulasi"
    location = "US"
}

# Make the bucket publicly accessible
resource "google_storage_object_access_control" "public_rule" {
  object = google_storage_bucket_object.static_site_src.name
  bucket = google_storage_bucket.website.name
  role = "READER"
  entity = "allUsers"
}

# Upload index.html to the bucket

resource "google_storage_bucket_object" "static_site_src" {
    name   = "index.html"
    bucket = google_storage_bucket.website.name
    source = "../website/index.html"
    content_type = "text/html"
}

# Reserve a static IP address
resource "google_compute_global_address" "website_ip" {
    name = "website-lb-ip"
}

# Get the managed DNS Zone
data "google_dns_managed_zone" "dns_zone" {
    name = "tulasi-site"
}
# Add the ip to the DNS

resource "google_dns_record_set" "website_dns" {
    name         = "website.${data.google_dns_managed_zone.dns_zone.dns_name}"
    type         = "A"
    ttl          = 300
    managed_zone = data.google_dns_managed_zone.dns_zone.name
    rrdatas     = [google_compute_global_address.website_ip.address]
}

# Add the bucket as a CDN backend
resource "google_compute_backend_bucket" "website_backend" {
    name        = "website-backend-bucket"
    bucket_name = google_storage_bucket.website.name
    description = "Contains files needed to serve the website"
    enable_cdn  = true
}

# Create a URL map to route requests to the backend bucket
resource "google_compute_url_map" "website_url_map" {
    name            = "website-url-map"
    default_service = google_compute_backend_bucket.website_backend.self_link
    host_rule {
        hosts        = ["*"]
        path_matcher = "allpaths"
    }
    path_matcher {
        name            = "allpaths"
        default_service = google_compute_backend_bucket.website_backend.self_link
      
    }
}

# Create a target HTTP proxy to route requests to the URL map
resource "google_compute_target_http_proxy" "website_http_proxy" {
    name    = "website-http-proxy"
    url_map = google_compute_url_map.website_url_map.self_link
}

# Create a global forwarding rule to route incoming requests to the HTTP proxy
resource "google_compute_global_forwarding_rule" "website_forwarding_rule" {
    name       = "website-forwarding-rule"
    load_balancing_scheme = "EXTERNAL"
    ip_address = google_compute_global_address.website_ip.address
    ip_protocol = "TCP"
    port_range  = "80"
    target      = google_compute_target_http_proxy.website_http_proxy.self_link
}