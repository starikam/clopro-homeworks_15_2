# Домашнее задание к занятию «Вычислительные мощности. Балансировщики нагрузки - Викторов Михаил»

## Задание

## Задание 1. Yandex Cloud 

**Что нужно сделать**

1. Создать бакет Object Storage и разместить в нём файл с картинкой:

 - Создать бакет в Object Storage с произвольным именем (например, _имя_студента_дата_).
 - Положить в бакет файл с картинкой.
 - Сделать файл доступным из интернета.
 
2. Создать группу ВМ в public подсети фиксированного размера с шаблоном LAMP и веб-страницей, содержащей ссылку на картинку из бакета:

 - Создать Instance Group с тремя ВМ и шаблоном LAMP. Для LAMP рекомендуется использовать `image_id = fd827b91d99psvq5fjit`.
 - Для создания стартовой веб-страницы рекомендуется использовать раздел `user_data` в [meta_data](https://cloud.yandex.ru/docs/compute/concepts/vm-metadata).
 - Разместить в стартовой веб-странице шаблонной ВМ ссылку на картинку из бакета.
 - Настроить проверку состояния ВМ.
 
3. Подключить группу к сетевому балансировщику:

 - Создать сетевой балансировщик.
 - Проверить работоспособность, удалив одну или несколько ВМ.
4. (дополнительно)* Создать Application Load Balancer с использованием Instance group и проверкой состояния.

Полезные документы:

- [Compute instance group](https://registry.terraform.io/providers/yandex-cloud/yandex/latest/docs/resources/compute_instance_group).
- [Network Load Balancer](https://registry.terraform.io/providers/yandex-cloud/yandex/latest/docs/resources/lb_network_load_balancer).
- [Группа ВМ с сетевым балансировщиком](https://cloud.yandex.ru/docs/compute/operations/instance-groups/create-with-balancer).

---

## Задание 1. Yandex Cloud

### 1. Создать бакет Object Storage и разместить в нём файл с картинкой

В [storage.tf](storage.tf) создал бакет `netology-viktorov-136b67e7` и загрузил в него [схему стенда](assets/network.png). Для файла `network.png` установил ACL `public-read`.

По [прямой ссылке на картинку](https://storage.yandexcloud.net/netology-viktorov-136b67e7/network.png) без авторизации получил HTTP 200 и `Content-Type: image/png`. Контрольные суммы SHA-256 исходного и скачанного файлов совпали.

![Публичный доступ к network.png и сравнение SHA-256](shots/05-storage.png)

### 2. Создать группу ВМ в public подсети фиксированного размера с шаблоном LAMP и веб-страницей, содержащей ссылку на картинку из бакета

В зоне `ru-central1-a` квоту на диски заняли ВМ из [первого задания](README.md). В той же сети `netology-network` добавил публичную подсеть `public-d` с диапазоном `192.168.30.0/24` в зоне `ru-central1-d`. Подсеть описана в [network.tf](network.tf).

В [lamp.tf](lamp.tf) задал фиксированный размер группы `netology-lamp` - три ВМ. Для каждой указал образ LAMP `fd827b91d99psvq5fjit`, два vCPU, 2 ГБ оперативной памяти и диск `network-hdd` на 3 ГБ. У ВМ только внутренние адреса. Входящий HTTP разрешён на порту 80.

Скрипт [lamp-init.sh.tftpl](lamp-init.sh.tftpl) передаётся через `metadata.user-data`. При первом запуске он создаёт `/var/www/html/index.html` с именем ВМ, внутренним адресом и ссылкой на картинку в Object Storage. Браузер загружает картинку прямо из бакета.

### 3. Подключить группу к сетевому балансировщику

В [balancer.tf](balancer.tf) подключил к `netology-lamp-nlb` целевую группу `netology-lamp-targets`. Балансировщик принимает TCP-соединения на порту 80 и проверяет страницу `/` по HTTP каждые 2 секунды.

Открыл [страницу через балансировщик](http://89.169.140.205/). Все три ВМ получили статус `RUNNING_ACTUAL`, а в целевой группе - `HEALTHY`.

![Подсеть, группа LAMP и три доступные цели балансировщика](shots/06-group.png)

![Страница с адресом ВМ и картинкой из Object Storage](shots/07-page.png)

Отправил 30 запросов с отдельным TCP-соединением для каждого. Все вернули HTTP 200. По адресам на странице видно, что ответили все три ВМ.

![Распределение 30 запросов до удаления ВМ](shots/08-before.png)

### Проверка после удаления ВМ

Через метод `InstanceGroup.DeleteInstances` удалил ВМ с адресом `192.168.30.21`. После завершения операции снова отправил 30 запросов на тот же адрес балансировщика. Все 30 вернули HTTP 200. ВМ `192.168.30.4` ответила 12 раз, ВМ `192.168.30.8` - 18 раз.

![Две оставшиеся ВМ и 30 успешных запросов после удаления](shots/09-deleted.png)

Удаление через API уменьшило целевой размер группы до двух ВМ. В конфигурации Terraform по-прежнему задано три. Повторный `terraform plan` показал изменение `size = 2 -> 3`. Применил этот план командой `terraform apply`.

Новая ВМ получила адрес `192.168.30.18`. После проверки здоровья она ответила на 11 из 30 запросов. Все 30 вернули HTTP 200. Обновил состояние Terraform командой `terraform apply -refresh-only`. Итоговый `terraform plan` показал `No changes`.

![Три ВМ после восстановления группы и 30 успешных запросов](shots/10-recovery.png)

## Запуск

Конфигурация общая для двух заданий. В [terraform.tfvars.example](terraform.tfvars.example) добавлены имя бакета и имя сервисного аккаунта группы. Для группы нужны права на управление ВМ и целевой группой, для загрузки файла - доступ к Object Storage.

```bash
export TF_CLI_CONFIG_FILE="$PWD/.terraformrc"
export YC_SERVICE_ACCOUNT_KEY_FILE="$HOME/.authorized_key.json"
terraform init
terraform validate
terraform plan
terraform apply
terraform output -raw image_url
terraform output -raw balancer_url
```

Для проверки распределения запросов можно запустить из каталога проекта следующую команду. Каждый вызов `curl` создаёт новое соединение. В ответе ищем адрес ВМ, которая отдала страницу.

```bash
url=$(terraform output -raw balancer_url)
for i in {1..30}; do
  curl -fsS --max-time 5 "$url" | sed -n 's/.*<code id="ip">\([^<]*\)<.*/\1/p'
done | sort | uniq -c
```
