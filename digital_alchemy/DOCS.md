# 🏃‍♀️ Digital Alchemy Code Runner

This addon acts as a simple configurable execution container for applications based on Digital Alchemy.
It defaults to the `bun` runtime, and also supports `node` and `tsx` via Alpine-packaged Node.js. It is intended for working with builds of `@digital-alchemy` Home Automation applications.

The image ships a current Bun. When `run_mode` is `bun`, Code Runner reads `packageManager` from the deployed `package.json` at boot. If that field is `bun@x.y.z` and it differs from the running Bun, the requested version is installed before `bun install` and cached in the add-on’s `/data` so later restarts reuse it. If `packageManager` is missing or names another tool, the image Bun is used.

Registry installs (npm / Yarn / Bun) skip package versions published in the last 48 hours as a supply-chain attack mitigation.

- [Project docs](https://docs.digital-alchemy.app)
- [Code Runner guide](https://docs.digital-alchemy.app/docs/home-automation/quickstart/haos/addon)
- [Discord](https://discord.gg/JkZ35Gv97Y)

## Usage

### 🏗️ Creating Builds

The code runner addon is intended to run builds of automation code, instead of acting as a dev server that runs code from `src/`.
Builds are stored in the `/share` folder, and are produced from inside the **Code Server** addon via package commands provided in the quickstart project.

```bash
yarn build:deploy
```

This command will:

1. Create a backup of the previous deploy
2. Remove old deployment `src/`, `node_modules/`, & related lockfiles
3. Update deployment `package.json`
4. Produce a new deployment `src/`

Dependencies are reinstalled at boot next boot using the addon to ensure proper compatibility.
This makes the first boot after a deploy take slightly longer to start

### 🧯 Rollback

In case your new build fails to live up to expectations, you roll back to the snapshot taken during the deployment process.

```bash
yarn rollback
```

> ⚠️ This will replace ALL data, including synapse database & `node_modules`

### 🔒 Providing Secrets

`@digital-alchemy/core` has a built in configuration loader suitable for providing secrets to your application.
A more complete description of the loader can be found in the [config and environment guide](https://docs.digital-alchemy.app/docs/core/guides/config-and-environment).

Your application will automatically have access to Home Assistant within the addon, but if you wish to integrate with other tools that require API keys, these can be provided by several mechanisms.

Using the example of setting the `TOKEN` configuration for your application (`config.home_automation.TOKEN` via `TServiceParams`):

#### `env` file

Applications will automatically look for a `.env` file as part of bootstrap.

> /share/home_automation/.env

```env
; {module_name}_{key}={value}
HOME_AUTOMATION_TOKEN=super_special_api_key
```

#### config file

You can also provide your configuration in structured configuration files.
These can be `ini`, `json`, or `yaml` formatted.
In yaml:

> Either path works:
>
> - /share/home_automation/.home_automation.yaml
> - /share/.home_automation.yaml

```yaml
home_automation:
  TOKEN: "super_special_api_key"
```
