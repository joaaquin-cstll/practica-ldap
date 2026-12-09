# -*- mode: ruby -*-
# vi: set ft=ruby :

Vagrant.configure("2") do |config|
  config.vm.box = "debian/bookworm64"

  # Máquina 1: Servidor DNS (bind9)
  config.vm.define "dns" do |dns|
    dns.vm.hostname = "dns.joaquin.test"
    dns.vm.network "private_network", ip: "192.168.57.5"
    dns.vm.provider "virtualbox" do |vb|
      vb.name = "practica-ldap-dns"
      vb.memory = "512"
      vb.cpus = 1
    end
    dns.vm.provision "shell", path: "provision/dns.sh"
  end

  # Máquina 2: Servidor de negocio (Apache2)
  config.vm.define "negocio" do |negocio|
    negocio.vm.hostname = "negocio.joaquin.test"
    negocio.vm.network "private_network", ip: "192.168.57.7"
    negocio.vm.provider "virtualbox" do |vb|
      vb.name = "practica-ldap-negocio"
      vb.memory = "512"
      vb.cpus = 1
    end
    negocio.vm.provision "shell", path: "provision/negocio.sh"
  end

  # Máquina 3: Servidor LDAP (OpenLDAP)
  config.vm.define "ldap" do |ldap|
    ldap.vm.hostname = "ldap.joaquin.test"
    ldap.vm.network "private_network", ip: "192.168.57.8"
    ldap.vm.provider "virtualbox" do |vb|
      vb.name = "practica-ldap-ldap"
      vb.memory = "512"
      vb.cpus = 1
    end
    ldap.vm.provision "shell", path: "provision/ldap.sh"
  end
end
