#!/bin/bash

# Script for installing Docker, Docker Compose, Python and Django
# Checks if a tool is already installed to avoid reinstalling it

# Update package list
sudo apt update

# Install Docker
if command -v docker &> /dev/null; then
    echo "Docker is already installed"
else
    echo "Installing Docker..."
    sudo apt install -y docker.io
fi

# Install Docker Compose
if command -v docker-compose &> /dev/null; then
    echo "Docker Compose is already installed"
else
    echo "Installing Docker Compose..."
    sudo apt install -y docker-compose
fi

# Install Python 3 and pip
if command -v python3 &> /dev/null; then
    echo "Python is already installed ($(python3 --version))"
else
    echo "Installing Python..."
    sudo apt install -y python3 python3-pip
fi

# Install Django via pip
if pip3 show django &> /dev/null; then
    echo "Django is already installed"
else
    echo "Installing Django..."
    pip3 install django
fi

echo "All tools are installed!"
