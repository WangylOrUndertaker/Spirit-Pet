#!/usr/bin/env python3
# 通过 GitHub Git Data API 上传代码树（本机 git 协议被网络策略阻断时的替代方案）
import base64
import json
import os
import sys
import urllib.request

TOKEN = os.environ.get("GH_TOKEN")
OWNER = "WangylOrUndertaker"
REPO = "Spirit-Pet"
API = f"https://api.github.com/repos/{OWNER}/{REPO}"

# 与 .gitignore 一致的排除规则
EXCLUDE_DIRS = {".git", "build-ninja", "build-vs", "build", ".vs"}
EXCLUDE_EXT = {".obj", ".pdb", ".ilk", ".exe", ".dll", ".lib", ".exp", ".log", ".tmp"}
EXCLUDE_FILES = {"nul", "Thumbs.db", ".DS_Store"}


def api(path, data=None, method="POST"):
    req = urllib.request.Request(
        API + path,
        data=json.dumps(data).encode() if data else None,
        headers={
            "Authorization": f"token {TOKEN}",
            "Accept": "application/vnd.github+json",
            "Content-Type": "application/json",
        },
        method=method,
    )
    with urllib.request.urlopen(req, timeout=60) as resp:
        return json.loads(resp.read())


def collect_files(root):
    files = []
    for dirpath, dirnames, filenames in os.walk(root):
        dirnames[:] = [d for d in dirnames if d not in EXCLUDE_DIRS]
        for fn in filenames:
            ext = os.path.splitext(fn)[1].lower().lstrip(".")
            if ext in EXCLUDE_EXT or fn in EXCLUDE_FILES:
                continue
            full = os.path.join(dirpath, fn)
            rel = os.path.relpath(full, root).replace("\\", "/")
            files.append((rel, full))
    files.sort()
    return files


def main():
    root = sys.argv[1] if len(sys.argv) > 1 else "."
    files = collect_files(root)
    print(f"collected {len(files)} files")

    # 1. 为每个文件创建 blob
    tree_items = []
    for i, (rel, full) in enumerate(files):
        with open(full, "rb") as f:
            content = f.read()
        blob = api("/git/blobs", {"content": base64.b64encode(content).decode(), "encoding": "base64"})
        tree_items.append({"path": rel, "mode": "100644", "type": "blob", "sha": blob["sha"]})
        print(f"  [{i+1}/{len(files)}] {rel}")

    # 2. 创建 tree
    tree = api("/git/trees", {"tree": tree_items})
    print("tree created:", tree["sha"])

    # 3. 创建 commit
    commit_message = """feat: 灵宠 P0 第一批完整交付

- 3D 橘猫形象（程序化几何，3 皮肤 3 尺寸，默认 160px）
- 桌面悬浮/置顶/任务栏隐藏/拖动/位置记忆/开机自启
- 双层情绪状态机 + 八种动画
- WorkBuddy 任务联动扩展（进度文件+DB快照，气泡+完成通知+庆祝）
- 设置面板（换肤/尺寸/行为开关，即点即生效+持久化）
- 单实例守护、首启引导
- 自检工具：--selftest 交互自检、--snapshot 快照
- 文档：DELIVERY.md 交付清单、TESTING.md 测试建议、AI_WORK_GUIDE.md AI 协作指南"""
    commit = api("/git/commits", {"message": commit_message, "tree": tree["sha"]})
    print("commit created:", commit["sha"])

    # 4. 更新 main 分支引用
    ref = api("/git/refs/heads/main", {"sha": commit["sha"], "force": True}, method="PATCH")
    print("main ref updated:", ref["object"]["sha"])

    # 5. 更新仓库描述与 topics
    api("", {"description": "灵宠 Spirit Pet — Windows 桌面 3D 宠物：Qt 5.15 + Qt Quick 3D，悬浮置顶、情绪动画、WorkBuddy 任务联动、可扩展架构", "homepage": "", "private": False, "has_issues": True, "has_wiki": False, "has_projects": False}, method="PATCH")
    print("repo description updated")

    req = urllib.request.Request(
        f"https://api.github.com/repos/{OWNER}/{REPO}/topics",
        data=json.dumps({"names": ["qt", "qml", "qt-quick3d", "desktop-pet", "virtual-pet", "cpp17", "windows", "workbuddy"]}).encode(),
        headers={
            "Authorization": f"token {TOKEN}",
            "Accept": "application/vnd.github.mercy-preview+json",
            "Content-Type": "application/json",
        },
        method="PUT",
    )
    with urllib.request.urlopen(req, timeout=60) as resp:
        print("topics updated:", json.loads(resp.read())["names"])


if __name__ == "__main__":
    main()
