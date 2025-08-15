# Networking for Private Connectivity
resource "google_compute_network" "vpc_network" {
  project                         = var.project_id
  name                            = "datastream-vpc"
  auto_create_subnetworks         = false
  delete_default_routes_on_create = false
}

resource "google_compute_subnetwork" "subnet" {
  project                  = var.project_id
  name                     = "datastream-subnet"
  ip_cidr_range            = "10.2.0.0/24"
  region                   = var.region
  network                  = google_compute_network.vpc_network.id
  private_ip_google_access = true
}

# Reserve IP range for Private Service Access (Cloud SQL, Datastream etc)
resource "google_compute_global_address" "private_ip_address" {
  project       = var.project_id
  name          = "datastream-private-ip-alloc"
  purpose       = "VPC_PEERING"
  address_type  = "INTERNAL"
  prefix_length = 16 # large but safe for POC
  network       = google_compute_network.vpc_network.id

  depends_on = [google_project_service.apis["compute.googleapis.com"]]
}

# Establish Peering for Google Services (like Cloud SQL Private IP & Datastream)
resource "google_service_networking_connection" "private_vpc_connection" {
  network                 = google_compute_network.vpc_network.id
  service                 = "servicenetworking.googleapis.com"
  reserved_peering_ranges = [google_compute_global_address.private_ip_address.name]

  depends_on = [
    google_project_service.apis["servicenetworking.googleapis.com"],
    google_compute_global_address.private_ip_address,
  ]
}

# Firewall Rule to Allow Internal Traffic (Including Datastream -> SQL)
resource "google_compute_firewall" "allow_internal_for_poc" {
  project = var.project_id
  name    = "allow-internal"
  network = google_compute_network.vpc_network.name

  # Allow traffic FROM your key internal ranges:
  source_ranges = [
    google_compute_subnetwork.subnet.ip_cidr_range, # e.g., "10.2.0.0/24" (for VM)
    var.datastream_private_ip_range                 # e.g., "10.3.0.0/29" (for Datastream)
    # Add any other internal subnets if needed
  ]

  # Allow traffic TO any destination within the network on common ports
  # A broad allow for internal traffic is common for simplicity,
  # but you could restrict destination_ranges if needed.
  # You could also restrict ports, but allowing all makes debugging easier initially.
  allow {
    protocol = "tcp"
    ports    = ["5432"]
  }
  allow {
    protocol = "udp"
  }
  allow {
    protocol = "icmp" # Allows ping within the network
  }

  description = "Allow internal traffic between subnets and Datastream private connection range for POC"
  # Use a standard priority, or one higher than default denies (lower number = higher priority)
  priority = 1000

  depends_on = [google_compute_network.vpc_network]
}

# Firewall Rule to Allow SSH via IAP
resource "google_compute_firewall" "allow_ssh_from_iap" {
  project = var.project_id
  name    = "allow-ssh-from-iap"
  network = google_compute_network.vpc_network.name

  # Allow traffic from the IAP service that gcloud ssh uses
  source_ranges = ["35.235.240.0/20"]

  allow {
    protocol = "tcp"
    ports    = ["22"]
  }

  description = "Allow SSH connections from Google's Identity-Aware Proxy"
}
