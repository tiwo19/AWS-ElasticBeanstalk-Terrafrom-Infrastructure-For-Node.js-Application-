#--------------------------------------------------------------
# VPC Module - Input Variables
#--------------------------------------------------------------

variable "environment" {
  description = "Environment name (e.g., dev, staging, prod)"
  type        = string
}

variable "tags" {
  description = "Tags to apply to all resources"
  type        = map(string)
  default     = {}
}

#--------------------------------------------------------------
# VPC Configuration
#--------------------------------------------------------------

variable "vpc_cidr" {
  description = "CIDR block for the VPC"
  type        = string
  default     = "10.0.0.0/16"
}

variable "az_count" {
  description = "Number of Availability Zones to use"
  type        = number
  default     = 2
}

variable "availability_zones" {
  description = "List of specific availability zones to use (leave empty to auto-select)"
  type        = list(string)
  default     = []
}

#--------------------------------------------------------------
# NAT Gateway Configuration
#--------------------------------------------------------------

variable "enable_nat_gateway" {
  description = "Enable NAT Gateway for private subnet internet access"
  type        = bool
  default     = true
}

variable "single_nat_gateway" {
  description = <<-EOT
    Use a single NAT Gateway for all AZs (cost savings for dev/staging).
    Set to false for production to have one NAT per AZ (high availability).
  EOT
  type        = bool
  default     = true
}

#--------------------------------------------------------------
# Application Configuration
#--------------------------------------------------------------

variable "app_port" {
  description = "Port the application listens on"
  type        = number
  default     = 8080
}

variable "enable_ssh_access" {
  description = "Enable SSH access to application instances"
  type        = bool
  default     = false
}

variable "ssh_cidr_blocks" {
  description = "CIDR blocks allowed for SSH access (if enabled)"
  type        = list(string)
  default     = []
}

#--------------------------------------------------------------
# Flow Logs Configuration
#--------------------------------------------------------------

variable "enable_flow_logs" {
  description = "Enable VPC Flow Logs for network monitoring"
  type        = bool
  default     = false
}

variable "flow_logs_retention_days" {
  description = "Number of days to retain flow logs in CloudWatch"
  type        = number
  default     = 30
}
