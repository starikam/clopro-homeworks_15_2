variable "bucket_name" {
  description = "Глобально уникальное имя бакета Object Storage"
  type        = string
}

resource "yandex_storage_bucket" "pictures" {
  bucket    = var.bucket_name
  folder_id = var.folder_id
}

resource "yandex_storage_object" "network" {
  acl          = "public-read"
  bucket       = yandex_storage_bucket.pictures.bucket
  key          = "network.png"
  source       = "${path.module}/assets/network.png"
  source_hash  = filemd5("${path.module}/assets/network.png")
  content_type = "image/png"
}

locals {
  image_url = "https://storage.yandexcloud.net/${yandex_storage_object.network.bucket}/${yandex_storage_object.network.key}"
}

output "image_url" {
  value = local.image_url
}
