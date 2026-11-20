data "azurerm_client_config" "current" {}

resource "azurerm_resource_group" "aap_tf_demo" {
  name     = var.az_resource_group
  location = var.az_region
  tags     = var.web_tags_base
}

resource "azurerm_virtual_network" "aap_tf_demo" {
  name                = var.web_vnet_name
  address_space       = ["10.0.0.0/16"]
  location            = azurerm_resource_group.aap_tf_demo.location
  resource_group_name = azurerm_resource_group.aap_tf_demo.name
  tags                = var.web_tags_base
}

resource "azurerm_subnet" "aap_tf_demo" {
  name                 = var.web_subnet_name
  resource_group_name  = azurerm_resource_group.aap_tf_demo.name
  virtual_network_name = azurerm_virtual_network.aap_tf_demo.name
  address_prefixes     = ["10.0.2.0/24"]
}

resource "azurerm_network_security_group" "aap_tf_demo" {
  name                = var.web_nsg_name
  resource_group_name = azurerm_resource_group.aap_tf_demo.name
  location            = azurerm_resource_group.aap_tf_demo.location
  tags                = var.web_tags_base

  security_rule {
    name                       = "ssh"
    priority                   = 100
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_address_prefix      = "*"
    source_port_range          = "*"
    destination_address_prefix = "*"
    destination_port_range     = "22"
    description                = "allow ssh mgmt of vms"
  }

  security_rule {
    name                       = "https"
    priority                   = 101
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_address_prefix      = "*"
    source_port_range          = "*"
    destination_address_prefix = "*"
    destination_port_range     = "443"
    description                = "allow https traffic for web server"
  }

  security_rule {
    name                       = "http"
    priority                   = 102
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_address_prefix      = "*"
    source_port_range          = "*"
    destination_address_prefix = "*"
    destination_port_range     = "80"
    description                = "allow http traffic for web server"
  }
}

resource "azurerm_subnet_network_security_group_association" "aap_tf_demo" {
  subnet_id                 = azurerm_subnet.aap_tf_demo.id
  network_security_group_id = azurerm_network_security_group.aap_tf_demo.id
}

resource "azurerm_public_ip" "aap_tf_demo" {
  count               = 2
  name                = "web-demo-pip-${count.index}"
  location            = azurerm_resource_group.aap_tf_demo.location
  resource_group_name = azurerm_resource_group.aap_tf_demo.name
  allocation_method   = "Static"
  tags                = var.web_tags_base
}

resource "azurerm_network_interface" "aap_tf_demo" {
  count               = 2
  name                = "${var.web_nic_name}${count.index}"
  location            = azurerm_resource_group.aap_tf_demo.location
  resource_group_name = azurerm_resource_group.aap_tf_demo.name
  tags                = var.web_tags_base

  ip_configuration {
    name                          = "web-demo-ip-configuration"
    primary                       = true
    subnet_id                     = azurerm_subnet.aap_tf_demo.id
    private_ip_address_allocation = "Dynamic"
    public_ip_address_id          = azurerm_public_ip.aap_tf_demo[count.index].id
  }
}

resource "azurerm_ssh_public_key" "aap_tf_demo" {
  name                = var.aap_tf_demo_ssh_pubkey_name
  resource_group_name = azurerm_resource_group.aap_tf_demo.name
  location            = azurerm_resource_group.aap_tf_demo.location
  public_key          = var.aap_tf_demo_ssh_pubkey
  tags                = var.web_tags_base
}

resource "azurerm_linux_virtual_machine" "aap_tf_demo" {
  count                 = 2
  name                  = "${var.web_vm_name}${count.index}"
  location              = azurerm_resource_group.aap_tf_demo.location
  resource_group_name   = azurerm_resource_group.aap_tf_demo.name
  network_interface_ids = [azurerm_network_interface.aap_tf_demo[count.index].id]
  size                  = var.web_vm_size
  tags                  = var.web_tags_base

  source_image_reference {
    publisher = "RedHat"
    offer     = "RHEL"
    sku       = "10-lvm-gen2"
    version   = "latest"
  }

  admin_ssh_key {
    username   = var.aap_tf_demo_admin_username
    public_key = azurerm_ssh_public_key.aap_tf_demo.public_key
  }

  os_disk {
    caching              = "ReadWrite"
    storage_account_type = "Standard_LRS"
    name                 = "myosdisk${count.index}"
  }

  computer_name  = "${var.web_vm_name}${count.index}"
  admin_username = var.aap_tf_demo_admin_username
}

resource "azurerm_managed_disk" "aap_tf_demo" {
  count                = 2
  name                 = "${var.web_vm_name}-disk-${count.index}"
  location             = azurerm_resource_group.aap_tf_demo.location
  resource_group_name  = azurerm_resource_group.aap_tf_demo.name
  storage_account_type = "Standard_LRS"
  create_option        = "Empty"
  disk_size_gb         = "1024"
  tags                 = var.web_tags_base
}

resource "azurerm_virtual_machine_data_disk_attachment" "aap_tf_demo" {
  count              = 2
  managed_disk_id    = azurerm_managed_disk.aap_tf_demo[count.index].id
  virtual_machine_id = azurerm_linux_virtual_machine.aap_tf_demo[count.index].id
  lun                = "10"
  caching            = "ReadWrite"
}
