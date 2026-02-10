#!/bin/bash
# Get CodeArtifact authorization token and export it for Gradle
export CODEARTIFACT_AUTH_TOKEN=$(aws codeartifact get-authorization-token --domain nice-devops --domain-owner 369498121101 --profile nice-devops --query authorizationToken --output text)
if [ $? -eq 0 ]; then
    echo CodeArtifact token obtained successfully
else
    echo Failed to get CodeArtifact token
    return 1
fi