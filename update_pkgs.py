from pathlib import Path

import requests
import tomlkit


def get_latest_version(package):
    """Get the latest version of a package from PyPI."""
    try:
        response = requests.get(f"https://pypi.org/pypi/{package}/json", timeout=10)
        response.raise_for_status()
        return response.json()["info"]["version"]

    except requests.RequestException as e:
        print(f"Failed to check {package}: {e}")
        return None


def update_pyproject_pkgs():
    """ Update the pyproject.toml file with the latest package versions from PyPI. """

    pyproject_path = Path("pyproject.toml")
    content = pyproject_path.read_text(encoding="utf-8")
    data = tomlkit.parse(content)
    dependencies = data["tool"]["poetry"]["dependencies"]

    for package, current in dependencies.items():
        if package == "python":
            continue
        if not isinstance(current, str):
            continue
        latest = get_latest_version(package)
        if not latest:
            continue

        prefix = "^" if current.startswith("^") else ""
        new_version = f"{prefix}{latest}"
        if current != new_version:
            print(f"{package}: {current} -> {new_version}")
            dependencies[package] = new_version

    pyproject_path.write_text(tomlkit.dumps(data), encoding="utf-8")
    return data


def update_requirements_txt(pkg_data: dict):
    """ Update the requirements.txt file with the latest package versions from PyPI. """
    requirements_path = Path("requirements.txt")

    packages = []
    for package, current in pkg_data["tool"]["poetry"]["dependencies"].items():
        if package == "python":
            continue
        if not isinstance(current, str):
            continue
        latest = get_latest_version(package)
        if not latest:
            continue

        prefix = ">=" if current.startswith(">=") else ""
        new_version = f"{prefix}{latest}"
        if current != new_version:
            packages.append(f"{package}>={new_version}")

    with open(requirements_path, "w", encoding="utf-8") as f:
        f.write("\n".join(packages))


if __name__ == "__main__":
    pkg_data = update_pyproject_pkgs()
    update_requirements_txt(pkg_data)
