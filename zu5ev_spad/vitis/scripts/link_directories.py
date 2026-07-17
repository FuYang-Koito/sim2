#!/usr/bin/env python3

import os

import xml.etree.ElementTree as ET


def unix_workdir(ws):
    return ws.replace("\\", "/")


def new_link_resources_string(ws: str) -> str:
    return """
  <linkedResources>
    <link>
      <name>src/shared</name>
      <type>2</type>
      <location>{}/shared</location>
    </link>
  </linkedResources>
""".format(
        unix_workdir(ws)
    )


def link_shared_dirs(ws: str, vitis_project_file: str) -> None:
    tree = ET.parse(vitis_project_file)

    root = tree.getroot()

    link_resources = root.find("linkedResources")

    if link_resources:
        root.remove(link_resources)

    elt = ET.fromstring(new_link_resources_string(ws))

    root.append(elt)

    # write back
    tree.write(vitis_project_file, encoding="UTF-8", xml_declaration=True)


def main():
    base_dir = os.path.dirname(__file__)
    workspace_dir = os.path.abspath(os.path.dirname(base_dir))

    for proj_file in [
        os.path.join(workspace_dir, "real-time", ".project"),
        os.path.join(workspace_dir, "spad-app", ".project"),
        os.path.join(workspace_dir, "spad-probing-app", ".project"),
        os.path.join(workspace_dir, "spad-data-process-app", ".project"),
    ]:
        link_shared_dirs(workspace_dir, proj_file)


if __name__ == "__main__":
    main()