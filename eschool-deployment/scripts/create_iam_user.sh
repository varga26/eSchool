#!/bin/bash
set -e

IAM_USER="eschool_admin"
POLICY_ARN="arn:aws:iam::aws:policy/AdministratorAccess"

echo "Checking if user $IAM_USER already exists..."
if aws iam get-user --user-name "$IAM_USER" > /dev/null 2>&1; then
    echo "User $IAM_USER already exists."
else
    echo "Creating IAM user: $IAM_USER..."
    aws iam create-user --user-name "$IAM_USER"
fi

echo "Attaching AdministratorAccess policy to $IAM_USER..."
aws iam attach-user-policy --user-name "$IAM_USER" --policy-arn "$POLICY_ARN"

echo "Creating access keys for $IAM_USER..."
ACCESS_KEY_JSON=$(aws iam create-access-key --user-name "$IAM_USER")

ACCESS_KEY_ID=$(echo "$ACCESS_KEY_JSON" | grep -o '"AccessKeyId": "[^"]*' | cut -d'"' -f4)
SECRET_ACCESS_KEY=$(echo "$ACCESS_KEY_JSON" | grep -o '"SecretAccessKey": "[^"]*' | cut -d'"' -f4)

if [ -z "$ACCESS_KEY_ID" ] || [ -z "$SECRET_ACCESS_KEY" ]; then
    echo "Failed to extract access keys. Please check the output manually."
    exit 1
fi

echo ""
echo "=========================================="
echo "IAM User: $IAM_USER"
echo "Access Key ID: $ACCESS_KEY_ID"
echo "Secret Access Key: $SECRET_ACCESS_KEY"
echo "=========================================="
echo ""
echo "Saving credentials to IAM_CREDENTIALS.txt"
cat << EOF > IAM_CREDENTIALS.txt
IAM User: $IAM_USER
Access Key ID: $ACCESS_KEY_ID
Secret Access Key: $SECRET_ACCESS_KEY
EOF

echo "Done!"
