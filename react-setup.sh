#!/bin/bash

# Get the name of the starting directory
START_DIR="$PWD"
cd "$START_DIR" || exit

# Step 1: Detect Next.js at current level or 1 level deep, and cd into it before anything else
IS_NEXT=false
if [ -f "package.json" ] && grep -q '"next"' package.json || [ -f "next.config.js" ] || [ -f "next.config.mjs" ] || [ -f "next.config.ts" ]; then
    IS_NEXT=true
else
    for dir in */; do
        [ -d "$dir" ] || continue
        if { [ -f "${dir}package.json" ] && grep -q '"next"' "${dir}package.json"; } || [ -f "${dir}next.config.js" ] || [ -f "${dir}next.config.mjs" ] || [ -f "${dir}next.config.ts" ]; then
            echo "Found Next.js app in ${dir%/}. Entering..."
            cd "$dir" || exit
            IS_NEXT=true
            break
        fi
    done
fi

PROJECT_DIR="$PWD"
REPO_NAME=$(basename "$PROJECT_DIR")
# Strip diacritics / non-ASCII for GitHub repo naming if needed (e.g., Soigné -> Soigne)
GH_REPO_NAME=$(LC_ALL=C printf '%s' "$REPO_NAME" | tr -cd 'A-Za-z0-9._-')
[ -z "$GH_REPO_NAME" ] && GH_REPO_NAME="app"

if [ "$IS_NEXT" = true ]; then
    echo "Detected Next.js project at $PROJECT_DIR. Skipping Vite."
else
    read -r -p "No Next.js detected. Is this a Vite/React project? (y/n): " IS_VITE
    if [[ "$IS_VITE" =~ ^[Yy]$ ]] && [ ! -f "package.json" ]; then
        echo "Scaffolding Vite React app in current directory..."
        npm create vite@latest . -- --template react
    fi
fi

# Step 2: Remove old node modules
echo "Cleaning up old node modules..."
rm -rf node_modules

# Step 3: Create or update .gitignore file with specific entries
echo "Creating or updating .gitignore file..."
cat <<EOL > .gitignore
# Logs
logs
*.log
npm-debug.log*
yarn-debug.log*
yarn-error.log*
lerna-debug.log*
.pnpm-debug.log*

# Diagnostic reports
report.[0-9]*.[0-9]*.[0-9]*.[0-9]*.json

# Runtime data
pids
*.pid
*.seed
*.pid.lock

# Dependency directories
node_modules/
jspm_packages/

# TypeScript cache
*.tsbuildinfo

# Optional npm cache directory
.npm

# Output of 'npm pack'
*.tgz

# Yarn Integrity file
.yarn-integrity

# dotenv environment variable files
.env*
.next
.cache/
dist
EOL

# Step 4: Initialize Git repository if not initialized
echo "Initializing Git repository..."
if [ ! -d .git ]; then
    git init
    echo "Git repository initialized."
fi

# Step 5: Check if the repository exists on GitHub
echo "Checking if the repository exists on GitHub..."
if ! gh repo view "$GH_REPO_NAME" > /dev/null 2>&1; then
    echo "Repository does not exist on GitHub. Creating..."
    gh repo create "$GH_REPO_NAME" --public
    if [ $? -eq 0 ]; then
        ACTUAL_URL=$(gh repo view "$GH_REPO_NAME" --json sshUrl -q .sshUrl 2>/dev/null)
        [ -z "$ACTUAL_URL" ] && ACTUAL_URL="git@github.com:JonniiRingo/${GH_REPO_NAME}.git"
        git remote add origin "$ACTUAL_URL" 2>/dev/null || git remote set-url origin "$ACTUAL_URL"
        echo "Remote repository added: $ACTUAL_URL"
    else
        echo "Failed to create remote repository."
        exit 1
    fi
else
    echo "Repository already exists on GitHub."
    ACTUAL_URL=$(gh repo view "$GH_REPO_NAME" --json sshUrl -q .sshUrl 2>/dev/null)
    [ -z "$ACTUAL_URL" ] && ACTUAL_URL="git@github.com:JonniiRingo/${GH_REPO_NAME}.git"
    git remote set-url origin "$ACTUAL_URL"
fi

# Step 6: Install or update dependencies
echo "Installing or updating dependencies..."

if [ "$IS_NEXT" = false ]; then
    # Install the latest versions of React and React-DOM explicitly for non-Next setups
    npm install react@latest react-dom@latest
fi

npm install

# Step 7: Add and commit changes to Git
echo "Adding and committing changes to Git..."
git add .
git commit -m "Initial commit with updated dependencies and setup"

# Step 8: Push changes to remote repository
echo "Pushing changes to remote repository..."
git branch -M main
git push -u origin main

if [ $? -eq 0 ]; then
    echo "Changes pushed successfully."
else
    echo "Failed to push changes."
    exit 1
fi

# Step 9: Start the development server
echo "Starting development server..."
npm run dev || npm start

echo "Project setup complete. Your project is running!"
