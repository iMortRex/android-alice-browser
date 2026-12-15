#!/usr/bin/env bash
# 安全回退一个、多个或全部已启用的 Alice 补丁。
#
# 工作方式：
#   1. 从 --base-ref 读取原始源文件到隔离临时目录。
#   2. 按 patches/mods/ 的文件名顺序重放全部补丁，得到“完整补丁状态”。
#   3. 排除目标补丁后重放其余补丁，得到“目标状态”。
#   4. 用三方合并把“完整补丁状态 -> 目标状态”的变化应用到当前工作区，
#      因而只撤销目标补丁，并保留同一文件中的其他补丁及无关改动。
#
# 默认只预览。必须显式指定 --apply 才会写回 Chromium 工作区。

set -euo pipefail

SCRIPT_DIR=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
PROJECT_ROOT="$SCRIPT_DIR"
WORK_ROOT="${ALICE_CHROMIUM_ROOT:-$PROJECT_ROOT/chromium/src}"
PATCHES_DIR="$PROJECT_ROOT/patches/mods"
BASE_REF="${ALICE_REVERT_BASE_REF:-HEAD}"
BASE_ARCHIVE="${ALICE_REVERT_BASE_ARCHIVE:-}"
BACKUP_DIR=""
APPLY=0
REVERT_ALL=0
LIST_ONLY=0
KEEP_TEMP=0
ASSUME_YES=0
SELECTORS=()

usage() {
    cat <<'EOF'
用法:
  ./revert-alice-patches.sh --list
  ./revert-alice-patches.sh [选项] <补丁...>
  ./revert-alice-patches.sh [选项] --all

说明:
  默认只预览并执行三方合并检查，不修改任何源码。
  添加 --apply 后才把无冲突结果写回工作区。

选择补丁:
  0097                         按编号选择
  0097-foo.sh                  按文件名选择
  patches/mods/0097-foo.sh     按路径选择
  --all                        退出全部已启用的 Alice 补丁

选项:
  --apply                      实际写回；省略时只预览
  --all                        选择全部已启用补丁
  --list                       列出可选择的补丁
  --base-ref <ref>             原始源码 Git ref；默认 HEAD
  --base-archive <tar>         对 Git 中不存在的原始文件提供 tar 基准
  --work-root <dir>            Chromium 工作树；默认 chromium/src
  --backup-dir <dir>           修改前备份目录；必须不存在或为空
  -y, --yes                    自动接受检测到的依赖补丁
  --keep-temp                  保留临时构建目录以便排查
  -h, --help                   显示帮助

安全行为:
  - 不使用 git reset / restore / checkout / clean。
  - 只处理目标补丁确实发生变化的文件。
  - 依赖冲突、三方合并冲突或非普通文件都只报告，不覆盖。
  - 补丁新增的文件会移入备份目录，不直接删除。
  - 自动找出依赖目标补丁的补丁，列出完整闭包并询问是否继续。
EOF
}

die() {
    printf '错误: %s\n' "$*" >&2
    exit 1
}

while (($#)); do
    case "$1" in
        --apply)
            APPLY=1
            shift
            ;;
        --all)
            REVERT_ALL=1
            shift
            ;;
        --list)
            LIST_ONLY=1
            shift
            ;;
        --base-ref)
            (($# >= 2)) || die "--base-ref 缺少参数"
            BASE_REF=$2
            shift 2
            ;;
        --base-ref=*)
            BASE_REF=${1#*=}
            shift
            ;;
        --base-archive)
            (($# >= 2)) || die "--base-archive 缺少参数"
            BASE_ARCHIVE=$2
            shift 2
            ;;
        --base-archive=*)
            BASE_ARCHIVE=${1#*=}
            shift
            ;;
        --work-root)
            (($# >= 2)) || die "--work-root 缺少参数"
            WORK_ROOT=$2
            shift 2
            ;;
        --work-root=*)
            WORK_ROOT=${1#*=}
            shift
            ;;
        --backup-dir)
            (($# >= 2)) || die "--backup-dir 缺少参数"
            BACKUP_DIR=$2
            shift 2
            ;;
        --backup-dir=*)
            BACKUP_DIR=${1#*=}
            shift
            ;;
        --keep-temp)
            KEEP_TEMP=1
            shift
            ;;
        -y|--yes)
            ASSUME_YES=1
            shift
            ;;
        -h|--help)
            usage
            exit 0
            ;;
        --)
            shift
            SELECTORS+=("$@")
            break
            ;;
        -*)
            die "未知选项: $1"
            ;;
        *)
            SELECTORS+=("$1")
            shift
            ;;
    esac
done

[[ -d "$WORK_ROOT" ]] || die "Chromium 工作树不存在: $WORK_ROOT"
WORK_ROOT=$(cd -- "$WORK_ROOT" && pwd -P)
[[ -d "$PATCHES_DIR" ]] || die "补丁目录不存在: $PATCHES_DIR"

git -C "$WORK_ROOT" rev-parse --is-inside-work-tree >/dev/null 2>&1 ||
    die "不是 Git 工作树: $WORK_ROOT"
git -C "$WORK_ROOT" rev-parse --verify --quiet "$BASE_REF^{commit}" >/dev/null ||
    die "基准 ref 不存在: $BASE_REF"

if [[ -n "$BASE_ARCHIVE" && ! -f "$BASE_ARCHIVE" ]]; then
    die "基准 tar 不存在: $BASE_ARCHIVE"
fi

shopt -s nullglob
enabled_patches=("$PATCHES_DIR"/*.sh)
shopt -u nullglob
((${#enabled_patches[@]} > 0)) || die "没有找到已启用的补丁: $PATCHES_DIR/*.sh"

if ((LIST_ONLY)); then
    for patch in "${enabled_patches[@]}"; do
        printf '%s\n' "${patch##*/}"
    done
    exit 0
fi

if ((REVERT_ALL && ${#SELECTORS[@]} > 0)); then
    die "--all 不能与单个补丁选择同时使用"
fi
if ((!REVERT_ALL && ${#SELECTORS[@]} == 0)); then
    usage >&2
    exit 1
fi

resolve_selector() {
    local selector=$1
    local candidate
    local -a matches=()

    if [[ -f "$selector" ]]; then
        candidate=$(realpath -m -- "$selector")
        case "$candidate" in
            "$PATCHES_DIR"/*.sh)
                [[ "$candidate" == *.disable ]] &&
                    die "补丁已禁用: $selector"
                printf '%s\n' "$candidate"
                return 0
                ;;
            *)
                die "补丁不在 patches/mods 中: $selector"
                ;;
        esac
    fi

    if [[ "$selector" =~ ^[0-9]+$ ]]; then
        printf -v selector '%04d' "$((10#$selector))"
        shopt -s nullglob
        matches=("$PATCHES_DIR/$selector"-*.sh)
        shopt -u nullglob
    elif [[ "$selector" == *.sh ]]; then
        if [[ -f "$PATCHES_DIR/$selector" ]]; then
            matches=("$PATCHES_DIR/$selector")
        fi
    else
        shopt -s nullglob
        if [[ -f "$PATCHES_DIR/$selector" ]]; then
            matches=("$PATCHES_DIR/$selector")
        fi
        local -a prefix_matches=("$PATCHES_DIR/$selector"-*.sh)
        shopt -u nullglob
        ((${#prefix_matches[@]} == 0)) || {
            ((${#matches[@]} == 0)) || die "补丁选择有歧义: $selector"
            matches=("${prefix_matches[@]}")
        }
    fi

    ((${#matches[@]} == 1)) ||
        die "无法唯一解析补丁选择: $selector（命中 ${#matches[@]} 个）"
    printf '%s\n' "$(realpath -m -- "${matches[0]}")"
}

declare -a target_patches=()
declare -A is_target=()

if ((!REVERT_ALL)); then
    for selector in "${SELECTORS[@]}"; do
        patch=$(resolve_selector "$selector")
        if [[ -z ${is_target[$patch]+x} ]]; then
            target_patches+=("$patch")
            is_target["$patch"]=1
        fi
    done
else
    target_patches=("${enabled_patches[@]}")
fi

validate_relative_path() {
    local rel=$1

    [[ -n "$rel" ]] || die "发现空补丁路径"
    [[ "$rel" != /* ]] || die "补丁路径不能是绝对路径: $rel"
    [[ "$rel" != *$'\n'* ]] || die "补丁路径不能包含换行符"
    case "/$rel/" in
        *"/../"*|*"/./"*)
            die "补丁路径不能包含 . 或 .. 段: $rel"
            ;;
    esac
    case "$rel" in
        out/*|*/out/*)
            die "禁止处理 out/ 路径: $rel"
            ;;
    esac
}

declare -a referenced_paths=()
declare -A seen_path=()

collect_patch_paths() {
    local patch=$1
    local line value

    while IFS= read -r line || [[ -n "$line" ]]; do
        [[ "$line" =~ ^[[:space:]]*path[0-9]+= ]] || continue
        value=${line#*=}
        value=${value%$'\r'}
        value=${value#\"}
        value=${value%\"}
        value=${value#\'}
        value=${value%\'}
        validate_relative_path "$value"
        if [[ -z ${seen_path[$value]+x} ]]; then
            referenced_paths+=("$value")
            seen_path["$value"]=1
        fi
    done < "$patch"
}

for patch in "${enabled_patches[@]}"; do
    collect_patch_paths "$patch"
done

find_owner_repo() {
    local rel=$1
    local cursor
    local top

    cursor=$(dirname -- "$WORK_ROOT/$rel")
    while [[ "$cursor" == "$WORK_ROOT" || "$cursor" == "$WORK_ROOT/"* ]]; do
        if [[ -e "$cursor/.git" ]]; then
            top=$(git -C "$cursor" rev-parse --show-toplevel 2>/dev/null || true)
            if [[ -n "$top" ]]; then
                printf '%s\n' "$top"
                return 0
            fi
        fi
        [[ "$cursor" != "$WORK_ROOT" ]] || break
        cursor=$(dirname -- "$cursor")
    done

    printf '%s\n' "$WORK_ROOT"
}

materialize_git_file() {
    local rel=$1
    local dest=$2
    local owner
    local owner_rel
    local ref
    local object_type

    owner=$(find_owner_repo "$rel")
    owner_rel=${WORK_ROOT%/}/$rel
    owner_rel=${owner_rel#"${owner%/}/"}
    if [[ "$owner" == "$WORK_ROOT" ]]; then
        ref=$BASE_REF
    else
        ref=HEAD
    fi

    git -C "$owner" rev-parse --is-inside-work-tree >/dev/null 2>&1 ||
        return 1
    object_type=$(
        git -C "$owner" cat-file -t "$ref:$owner_rel" 2>/dev/null || true
    )
    [[ "$object_type" == blob ]] || return 1

    mkdir -p -- "$(dirname -- "$dest")"
    git -C "$owner" show "$ref:$owner_rel" >"$dest"
}

materialize_archive_file() {
    local rel=$1
    local dest=$2
    local archive=$3
    local member

    [[ -n "$archive" ]] || return 1
    for member in "$rel" "./$rel"; do
        mkdir -p -- "$(dirname -- "$dest")"
        if tar -xOf "$archive" -- "$member" >"$dest" 2>/dev/null; then
            return 0
        fi
        rm -f -- "$dest"
    done
    return 1
}

TMP_ROOT=$(mktemp -d "${TMPDIR:-/tmp}/alice-revert.XXXXXX")
BASE_TREE="$TMP_ROOT/base"
ALL_TREE="$TMP_ROOT/all"
TARGET_TREE=""
PLAN_TREE="$TMP_ROOT/plan"
mkdir -p -- "$BASE_TREE" "$ALL_TREE" "$PLAN_TREE"

cleanup() {
    local status=$?

    if ((KEEP_TEMP)); then
        printf '临时目录已保留: %s\n' "$TMP_ROOT" >&2
    else
        case "$TMP_ROOT" in
            */alice-revert.*)
                rm -rf -- "$TMP_ROOT"
                ;;
        esac
    fi
    exit "$status"
}
trap cleanup EXIT

for rel in "${referenced_paths[@]}"; do
    dest="$BASE_TREE/$rel"
    if materialize_git_file "$rel" "$dest"; then
        continue
    fi
    if materialize_archive_file "$rel" "$dest" "$BASE_ARCHIVE"; then
        continue
    fi
    rm -f -- "$dest"
done

copy_tree() {
    local source=$1
    local dest=$2

    mkdir -p -- "$dest"
    cp -a -- "$source"/. "$dest"/
}

LAST_FAILED_PATCH=""
LAST_FAILED_CODE=0
REPLAY_QUIET=0

replay_patches() {
    local tree=$1
    shift
    local patch
    local code

    LAST_FAILED_PATCH=""
    LAST_FAILED_CODE=0

    for patch in "$@"; do
        set +e
        if ((REPLAY_QUIET)); then
            (
                cd -- "$tree"
                bash "$patch"
            ) >/dev/null 2>&1
        else
            (
                cd -- "$tree"
                bash "$patch"
            )
        fi
        code=$?
        set -e
        case "$code" in
            0)
                ;;
            100)
                LAST_FAILED_PATCH=$patch
                LAST_FAILED_CODE=100
                if ((!REPLAY_QUIET)); then
                    printf '错误: 干净重放时补丁报告已应用: %s\n' \
                        "${patch##*/}" >&2
                fi
                return 1
                ;;
            *)
                LAST_FAILED_PATCH=$patch
                LAST_FAILED_CODE=$code
                if ((!REPLAY_QUIET)); then
                    printf '错误: 重放补丁失败（exit=%s）: %s\n' \
                        "$code" "${patch##*/}" >&2
                fi
                return 1
                ;;
        esac
    done
}

copy_tree "$BASE_TREE" "$ALL_TREE"
printf '重建完整补丁状态（%d 个补丁）...\n' "${#enabled_patches[@]}"
if ! replay_patches "$ALL_TREE" "${enabled_patches[@]}"; then
    die "无法从基准源码重建完整状态；未修改工作区"
fi

declare -A candidate_paths=()

collect_tree_paths() {
    local tree=$1
    local file rel
    local prefix=${tree%/}/

    while IFS= read -r -d '' file; do
        rel=${file#"$prefix"}
        candidate_paths["$rel"]=1
    done < <(find "$tree" \( -type f -o -type l \) -print0)
}

patch_id() {
    local id=${1##*/}
    printf '%s\n' "${id%%-*}"
}

patch_number() {
    local id

    id=$(patch_id "$1")
    if [[ "$id" =~ ^[0-9]+$ ]]; then
        printf '%d\n' "$((10#$id))"
    else
        printf '0\n'
    fi
}

extract_source_symbols() {
    local file=$1

    LC_ALL=C tr -cs 'A-Za-z0-9_' '\n' <"$file" |
        awk 'length($0) >= 8 && $0 ~ /Alice/ { print }' |
        sort -u
}

declare -a remaining_patches=()
declare -A dependency_reason=()
dependency_added_count=0

rebuild_remaining_patches() {
    local patch

    remaining_patches=()
    for patch in "${enabled_patches[@]}"; do
        [[ -n ${is_target[$patch]+x} ]] || remaining_patches+=("$patch")
    done
}

add_dependency() {
    local candidate=$1
    local reason=$2

    if [[ -n ${is_target[$candidate]+x} ]]; then
        return 1
    fi

    target_patches+=("$candidate")
    is_target["$candidate"]=1
    dependency_reason["$candidate"]=$reason
    ((dependency_added_count += 1))
    printf '检测到依赖补丁: %s（%s）\n' \
        "$(patch_id "$candidate")" "$reason"
}

rebuild_target_state() {
    local code

    while true; do
        rebuild_remaining_patches
        TARGET_TREE=$(mktemp -d "$TMP_ROOT/target-state.XXXXXX")
        copy_tree "$BASE_TREE" "$TARGET_TREE"
        printf '重建目标状态（排除 %d 个补丁）...\n' \
            "${#target_patches[@]}"

        if (( ${#remaining_patches[@]} == 0 )); then
            return 0
        fi

        REPLAY_QUIET=1
        set +e
        replay_patches "$TARGET_TREE" "${remaining_patches[@]}"
        code=$?
        set -e
        REPLAY_QUIET=0

        if ((code == 0)); then
            return 0
        fi
        if ((LAST_FAILED_CODE == 100)); then
            printf '错误: 排除补丁后重放时报告已应用: %s\n' \
                "${LAST_FAILED_PATCH##*/}" >&2
            return 1
        fi

        if ! add_dependency \
                "$LAST_FAILED_PATCH" \
                "排除当前补丁集合后无法继续重放"; then
            return 1
        fi
    done
}

declare -A removed_symbols=()
declare -a removed_symbol_list=()

collect_removed_symbols() {
    local rel all_file target_file symbol
    local -a changed_paths=()

    candidate_paths=()
    collect_tree_paths "$ALL_TREE"
    collect_tree_paths "$TARGET_TREE"
    mapfile -d '' changed_paths < <(
        printf '%s\0' "${!candidate_paths[@]}" | sort -z
    )

    removed_symbols=()
    removed_symbol_list=()
    for rel in "${changed_paths[@]}"; do
        all_file="$ALL_TREE/$rel"
        target_file="$TARGET_TREE/$rel"
        [[ -f "$all_file" ]] || continue

        if [[ -f "$target_file" ]]; then
            while IFS= read -r symbol; do
                [[ -n "$symbol" ]] && removed_symbols["$symbol"]=1
            done < <(
                comm -23 \
                    <(extract_source_symbols "$all_file") \
                    <(extract_source_symbols "$target_file")
            )
        else
            while IFS= read -r symbol; do
                [[ -n "$symbol" ]] && removed_symbols["$symbol"]=1
            done < <(extract_source_symbols "$all_file")
        fi
    done

    if (( ${#removed_symbols[@]} > 0 )); then
        mapfile -t removed_symbol_list < <(
            printf '%s\n' "${!removed_symbols[@]}" | sort
        )
    fi
}

if ((REVERT_ALL)); then
    TARGET_TREE=$(mktemp -d "$TMP_ROOT/target-state.XXXXXX")
    copy_tree "$BASE_TREE" "$TARGET_TREE"
else
    if ! rebuild_target_state; then
        die "无法重建排除目标补丁后的状态；未修改工作区"
    fi

    while true; do
        new_dependency=0
        minimum_target_num=999999
        hit=""

        collect_removed_symbols
        rebuild_remaining_patches

        for target in "${target_patches[@]}"; do
            target_num=$(patch_number "$target")
            if ((target_num < minimum_target_num)); then
                minimum_target_num=$target_num
            fi
        done

        for candidate in "${remaining_patches[@]}"; do
            candidate_num=$(patch_number "$candidate")
            if ((candidate_num <= minimum_target_num)); then
                continue
            fi

            hit=""
            for target in "${target_patches[@]}"; do
                target_id=$(patch_id "$target")
                if grep -Eq "(^|[^0-9])${target_id}([^0-9]|$)" "$candidate"; then
                    hit="引用目标编号 ${target_id}"
                    break
                fi
            done

            if [[ -z "$hit" ]]; then
                content=$(<"$candidate")
                for symbol in "${removed_symbol_list[@]}"; do
                    if [[ "$content" == *"$symbol"* ]]; then
                        hit="引用将被移除的符号 ${symbol}"
                        break
                    fi
                done
            fi

            if [[ -n "$hit" ]] &&
                    add_dependency "$candidate" "$hit"; then
                new_dependency=1
            fi
        done

        if ((!new_dependency)); then
            break
        fi
        if ! rebuild_target_state; then
            die "扩展依赖闭包后无法重建目标状态；未修改工作区"
        fi
    done

    if ((dependency_added_count > 0)); then
        printf '\n检测到需要同时回退的依赖补丁:\n'
        mapfile -t target_patches < <(
            printf '%s\n' "${target_patches[@]}" | sort
        )
        for target in "${target_patches[@]}"; do
            if [[ -n ${dependency_reason[$target]+x} ]]; then
                printf '  %s  %s\n' \
                    "$(patch_id "$target")" "${dependency_reason[$target]}"
            fi
        done
        printf '最终回退集合:'
        for target in "${target_patches[@]}"; do
            printf ' %s' "$(patch_id "$target")"
        done
        printf '\n'

        if ((!ASSUME_YES)); then
            if [[ ! -t 0 ]]; then
                die "检测到额外依赖；请在终端确认，或添加 --yes 自动接受"
            fi
            printf '是否按这个完整集合继续? [y/N] '
            IFS= read -r answer
            case "${answer,,}" in
                y|yes)
                    ;;
                *)
                    printf '已取消，未修改任何文件。\n'
                    exit 0
                    ;;
            esac
        fi
    fi
fi

candidate_paths=()
collect_tree_paths "$ALL_TREE"
collect_tree_paths "$TARGET_TREE"

mapfile -d '' sorted_paths < <(
    printf '%s\0' "${!candidate_paths[@]}" | sort -z
)

declare -a plan_kind=()
declare -a plan_rel=()
declare -a plan_candidate=()
declare -a conflict_lines=()

file_type() {
    local path=$1

    if [[ ! -e "$path" && ! -L "$path" ]]; then
        printf 'missing\n'
    elif [[ -f "$path" && ! -L "$path" ]]; then
        printf 'file\n'
    else
        printf 'other\n'
    fi
}

add_plan() {
    local kind=$1
    local rel=$2
    local candidate=$3

    plan_kind+=("$kind")
    plan_rel+=("$rel")
    plan_candidate+=("$candidate")
}

printf '检查目标文件差异...\n'
for rel in "${sorted_paths[@]}"; do
    all_file="$ALL_TREE/$rel"
    target_file="$TARGET_TREE/$rel"
    current_file="$WORK_ROOT/$rel"
    all_type=$(file_type "$all_file")
    target_type=$(file_type "$target_file")
    current_type=$(file_type "$current_file")

    if [[ "$all_type" == "$target_type" ]]; then
        if [[ "$all_type" == missing ]]; then
            continue
        fi
        if [[ "$all_type" == file ]] && cmp -s -- "$all_file" "$target_file"; then
            continue
        fi
        if [[ "$all_type" == other ]] &&
                [[ "$(readlink -- "$all_file")" == "$(readlink -- "$target_file")" ]]; then
            continue
        fi
    fi

    case "$all_type:$target_type" in
        file:missing)
            if [[ "$current_type" == missing ]]; then
                printf '  [已不存在] %s\n' "$rel"
                continue
            fi
            if [[ "$current_type" != file ]]; then
                conflict_lines+=("$rel: 目标应是普通文件，当前不是普通文件")
                continue
            fi
            if cmp -s -- "$current_file" "$all_file"; then
                add_plan remove "$rel" ""
                printf '  [移入备份] %s\n' "$rel"
            else
                conflict_lines+=("$rel: 当前文件在补丁修改之外还有差异")
            fi
            ;;
        missing:file)
            if [[ "$current_type" == missing ]]; then
                add_plan create "$rel" "$target_file"
                printf '  [恢复文件] %s\n' "$rel"
            elif [[ "$current_type" == file ]] &&
                    cmp -s -- "$current_file" "$target_file"; then
                printf '  [已是目标状态] %s\n' "$rel"
            else
                conflict_lines+=("$rel: 目标要恢复文件，但当前路径已经存在")
            fi
            ;;
        file:file)
            if [[ "$current_type" != file ]]; then
                conflict_lines+=("$rel: 当前缺失或不是普通文件")
                continue
            fi
            if cmp -s -- "$current_file" "$target_file"; then
                printf '  [已是目标状态] %s\n' "$rel"
                continue
            fi

            candidate="$PLAN_TREE/$rel"
            mkdir -p -- "$(dirname -- "$candidate")"

            if cmp -s -- "$current_file" "$all_file"; then
                cp -- "$target_file" "$candidate"
                add_plan modify "$rel" "$candidate"
                printf '  [直接还原] %s\n' "$rel"
                continue
            fi

            set +e
            git merge-file -p -- "$current_file" "$all_file" "$target_file" \
                >"$candidate"
            merge_status=$?
            set -e
            if [[ $merge_status -eq 0 ]]; then
                add_plan modify "$rel" "$candidate"
                printf '  [三方合并] %s\n' "$rel"
            elif ((merge_status > 0 && merge_status < 128)); then
                conflict_lines+=("$rel: 三方合并存在冲突，未生成修改")
            else
                conflict_lines+=(
                    "$rel: git merge-file 无法处理该文件（exit=$merge_status）"
                )
            fi
            ;;
        other:*|*:other)
            conflict_lines+=("$rel: 补丁目标包含符号链接或其他非普通文件")
            ;;
        *)
            conflict_lines+=("$rel: 无法识别的文件变化 $all_type -> $target_type")
            ;;
    esac
done

if (( ${#conflict_lines[@]} > 0 )); then
    printf '\n发现 %d 个冲突，未修改工作区:\n' "${#conflict_lines[@]}" >&2
    for line in "${conflict_lines[@]}"; do
        printf '  - %s\n' "$line" >&2
    done
    exit 2
fi

if (( ${#plan_rel[@]} == 0 )); then
    printf '\n没有需要修改的文件。\n'
    exit 0
fi

printf '\n计划变更: %d 个文件\n' "${#plan_rel[@]}"
if ((!APPLY)); then
    printf '当前为预览模式；确认后添加 --apply 执行。\n'
    exit 0
fi

if [[ -n "$BACKUP_DIR" ]]; then
    mkdir -p -- "$BACKUP_DIR"
    if [[ -n "$(find "$BACKUP_DIR" -mindepth 1 -print -quit)" ]]; then
        die "备份目录必须为空: $BACKUP_DIR"
    fi
    BACKUP_ROOT=$(cd -- "$BACKUP_DIR" && pwd -P)
else
    mkdir -p -- "$PROJECT_ROOT/backups"
    BACKUP_ROOT=$(mktemp -d "$PROJECT_ROOT/backups/reverts.XXXXXX")
fi
mkdir -p -- "$BACKUP_ROOT/files" "$BACKUP_ROOT/removed"

declare -a staged_paths=()

for ((i = 0; i < ${#plan_rel[@]}; i++)); do
    staged_paths+=("")
    rel=${plan_rel[i]}
    target="$WORK_ROOT/$rel"
    current_type=$(file_type "$target")

    if [[ "${plan_kind[i]}" == remove ]]; then
        continue
    fi

    if [[ "$current_type" == file ]]; then
        mkdir -p -- "$BACKUP_ROOT/files/$(dirname -- "$rel")"
        cp -a -- "$target" "$BACKUP_ROOT/files/$rel"
    fi

    mkdir -p -- "$(dirname -- "$target")"
    stage=$(mktemp "$(dirname -- "$target")/.alice-revert.XXXXXX")
    cp -- "${plan_candidate[i]}" "$stage"
    if [[ "$current_type" == file ]]; then
        chmod --reference="$target" "$stage"
    fi
    staged_paths[i]=$stage
done

rollback_apply() {
    local index rel target backup removed tmp staged

    for ((index = ${#plan_rel[@]} - 1; index >= 0; index--)); do
        rel=${plan_rel[index]}
        target="$WORK_ROOT/$rel"
        backup="$BACKUP_ROOT/files/$rel"
        removed="$BACKUP_ROOT/removed/$rel"

        if [[ -f "$backup" ]]; then
            mkdir -p -- "$(dirname -- "$target")"
            tmp=$(mktemp "$(dirname -- "$target")/.alice-revert-rollback.XXXXXX")
            cp -a -- "$backup" "$tmp"
            mv -f -- "$tmp" "$target" || true
        elif [[ -f "$removed" ]]; then
            mkdir -p -- "$(dirname -- "$target")"
            mv -f -- "$removed" "$target" || true
        elif [[ "${plan_kind[index]}" == create ]]; then
            rm -f -- "$target"
        fi
    done

    for staged in "${staged_paths[@]}"; do
        [[ -z "$staged" ]] || rm -f -- "$staged"
    done
}

apply_failed=0
for ((i = 0; i < ${#plan_rel[@]}; i++)); do
    rel=${plan_rel[i]}
    target=$WORK_ROOT/$rel
    case "${plan_kind[i]}" in
        modify|create)
            if ! mv -f -- "${staged_paths[i]}" "$target"; then
                printf '错误: 写入失败: %s\n' "$rel" >&2
                apply_failed=1
                break
            fi
            ;;
        remove)
            mkdir -p -- "$BACKUP_ROOT/removed/$(dirname -- "$rel")"
            if ! mv -- "$target" "$BACKUP_ROOT/removed/$rel"; then
                printf '错误: 移除补丁文件失败: %s\n' "$rel" >&2
                apply_failed=1
                break
            fi
            ;;
    esac
done

if ((apply_failed)); then
    rollback_apply
    die "写入失败，已尝试从备份恢复原状态"
fi

printf '\n回退完成: %d 个文件\n' "${#plan_rel[@]}"
printf '恢复备份位于: %s\n' "$BACKUP_ROOT"
