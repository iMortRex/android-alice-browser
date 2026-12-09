#!/bin/bash
# DevTools 元素树支持长按拖动

set -e

# 目标文件路径
path1="third_party/devtools-frontend/src/front_end/panels/elements/DOMTreeWidget.ts"
path2="third_party/devtools-frontend/src/front_end/panels/elements/domTreeWidget.css"

# 检测是否已应用
if grep -q 'Alice patch start 0094' "$path1"; then
    exit 100
fi

source "$(dirname -- "${BASH_SOURCE[0]}")/../../alice-patch-transaction.sh"

# 1) 视图输入增加触摸长按入口，并让拖动开始事件兼容 TouchEvent
#    （触摸拖动不使用 DragEvent/DataTransfer）。
sed -i 's#^  onDragStart: (node: SDK\.DOMModel\.DOMNode, event: DragEvent, textContent?: string) => boolean;$#  // Alice patch start 0094\
  onDragStart: (node: SDK.DOMModel.DOMNode, event: DragEvent|TouchEvent, textContent?: string) => boolean;\
  onTouchDragStart:\
      (node: SDK.DOMModel.DOMNode, isClosingTag: boolean, sourceRow: HTMLElement, event: TouchEvent) =>\
          void;\
  // Alice patch end 0094#' "$path1"

# 2) 把触摸拖动入口接到 DOMTreeWidget 实例。
sed -i '/^      onDragStart: (node: SDK\.DOMModel\.DOMNode, event: DragEvent, textContent?: string) =>$/c\
      // Alice patch start 0094\
      onDragStart: (node: SDK.DOMModel.DOMNode, event: DragEvent|TouchEvent, textContent?: string) =>\
      // Alice patch end 0094' "$path1"

# 关闭原生 HTML5 拖动，避免浏览器长按手势抢占自定义触摸拖动。
sed -i '/^          draggable=${isDraggable ? .true. : .false.}$/c\
          // Alice patch start 0094\
          draggable="false"\
          // Alice patch end 0094' "$path1"

sed -i '/^                    draggable=${isDraggable ? .true. : .false.}$/c\
                    // Alice patch start 0094\
                    draggable="false"\
                    // Alice patch end 0094' "$path1"

sed -i '/^    const classes = classMap({$/a\
      // Alice patch start 0094\
      "alice-touch-draggable": isDraggable,\
      // Alice patch end 0094' "$path1"

sed -i '/^                      .elements-drag-over.: isClosingTagDragOver,$/a\
                      // Alice patch start 0094\
                      "alice-touch-draggable": isDraggable,\
                      // Alice patch end 0094' "$path1"

sed -i '/^      onDragOver: (node: SDK\.DOMModel\.DOMNode, isClosingTag: boolean, event: DragEvent) =>$/i\
      // Alice patch start 0094\
      onTouchDragStart:\
          (node: SDK.DOMModel.DOMNode, isClosingTag: boolean, sourceRow: HTMLElement, event: TouchEvent) =>\
              this.beginTouchDrag(node, isClosingTag, sourceRow, event),\
      // Alice patch end 0094' "$path1"

# 3) 拖动开始方法兼容鼠标 DragEvent 和触摸 TouchEvent。
sed -i 's#^  onDragStart(node: SDK\.DOMModel\.DOMNode, event: DragEvent, textContent?: string): boolean {$#  // Alice patch start 0094\
  onDragStart(node: SDK.DOMModel.DOMNode, event: DragEvent|TouchEvent, textContent?: string): boolean {\
    // Alice patch end 0094#' "$path1"

sed -i '/^  onDragStart(node: /,/^  onDragOver(node: / s#^    if (event\.dataTransfer) {$#    // Alice patch start 0094\
    if (event instanceof DragEvent \&\& event.dataTransfer) {\
      // Alice patch end 0094#' "$path1"

# 4) 长按产生的文本选区不应阻止触摸拖动；鼠标拖动仍保留原有的选区保护。
sed -i '/^    const selection = target\.getComponentSelection();$/,/^        target\.hasSelection()) {$/c\
    // Alice patch start 0094\
    const selection = target.getComponentSelection();\
    if (!(event instanceof TouchEvent) \&\& selection \&\& selection.type === "Range" \&\&\
        !selection.isCollapsed \&\& selection.toString().length > 0 \&\& target.hasSelection()) {\
      // Alice patch end 0094' "$path1"

# 5) 在 devtools-tree 的 ShadowRoot 上委托原生触摸事件。行级 Lit 绑定可能不生效，
#    委托监听可以确保拖动源被识别；移动不足时仍允许正常滚动。
sed -i '/^  nodeBeingDragged(): SDK\.DOMModel\.DOMNode|null {$/i\
  // Alice patch start 0094\
  static readonly TOUCH_DRAG_DELAY_MS = 350;\
  static readonly TOUCH_DRAG_MOVE_TOLERANCE_PX = 8;\
\
  #touchDrag: {\
    touchId: number,\
    node: SDK.DOMModel.DOMNode,\
    isClosingTag: boolean,\
    sourceRow: HTMLElement,\
    startX: number,\
    startY: number,\
    timer: number,\
    active: boolean,\
    scrolling: boolean,\
    scrollElement: HTMLElement|null,\
    scrollStartTop: number,\
    targetRow: HTMLElement|null,\
    onTouchMove: (event: TouchEvent) => void,\
    onTouchEnd: (event: TouchEvent) => void,\
    onTouchCancel: (event: TouchEvent) => void,\
    onContextMenu: (event: Event) => void,\
  }|null = null;\
\
  beginTouchDrag(\
      node: SDK.DOMModel.DOMNode, isClosingTag: boolean, sourceRow: HTMLElement,\
      event: TouchEvent): void {\
    const firstTouch = event.changedTouches.item(0);\
    if (!firstTouch || event.touches.length !== 1 || !this.isValidDragSource(node)) {\
      return;\
    }\
    this.#endTouchDrag(/* update= */ false);\
\
    const state = {\
      touchId: firstTouch.identifier,\
      node,\
      isClosingTag,\
      sourceRow,\
      startX: firstTouch.clientX,\
      startY: firstTouch.clientY,\
      timer: 0,\
      active: false,\
      scrolling: false,\
      scrollElement: null,\
      scrollStartTop: 0,\
      targetRow: null,\
      onTouchMove: (moveEvent: TouchEvent): void => {\
        const current = this.#touchDrag;\
        if (!current) {\
          return;\
        }\
        const touch = this.#findTouch(moveEvent.touches, current.touchId);\
        if (!touch) {\
          return;\
        }\
        if (!current.active) {\
          const distance = Math.hypot(touch.clientX - current.startX, touch.clientY - current.startY);\
          if (!current.scrolling \&\& distance > DOMTreeWidget.TOUCH_DRAG_MOVE_TOLERANCE_PX) {\
            if (current.timer) {\
              window.clearTimeout(current.timer);\
              current.timer = 0;\
            }\
            current.scrolling = true;\
            current.scrollElement = this.#findScrollableParent(current.sourceRow);\
            current.scrollStartTop = current.scrollElement?.scrollTop ?? 0;\
          }\
          if (current.scrolling) {\
            if (moveEvent.cancelable) {\
              moveEvent.preventDefault();\
            }\
            if (current.scrollElement) {\
              current.scrollElement.scrollTop = current.scrollStartTop - (touch.clientY - current.startY);\
            }\
          }\
          return;\
        }\
        if (moveEvent.cancelable) {\
          moveEvent.preventDefault();\
        }\
        const target = this.#touchDragTargetAt(touch.clientX, touch.clientY);\
        if (!target || !this.isValidDragTarget(target.node)) {\
          current.targetRow?.classList.remove("elements-drag-over");\
          current.targetRow = null;\
          this.#dragOverNode = null;\
          return;\
        }\
        if (current.targetRow !== target.row) {\
          current.targetRow?.classList.remove("elements-drag-over");\
          current.targetRow = target.row;\
          current.targetRow.classList.add("elements-drag-over");\
        }\
        this.#dragOverNode = {node: target.node, isClosingTag: target.isClosingTag};\
      },\
      onTouchEnd: (endEvent: TouchEvent): void => {\
        const current = this.#touchDrag;\
        if (!current) {\
          return;\
        }\
        const touch = this.#findTouch(endEvent.changedTouches, current.touchId);\
        if (!touch) {\
          return;\
        }\
        if (!current.active) {\
          this.#endTouchDrag(/* update= */ false);\
          return;\
        }\
        if (endEvent.cancelable) {\
          endEvent.preventDefault();\
        }\
        const target = this.#touchDragTargetAt(touch.clientX, touch.clientY);\
        const dropTarget = target \&\& this.isValidDragTarget(target.node) ? target : null;\
        const draggedNode = current.node;\
        this.#endTouchDrag(/* update= */ false);\
        if (dropTarget) {\
          this.moveNode(draggedNode, dropTarget.node, dropTarget.isClosingTag);\
        } else {\
          SDK.OverlayModel.OverlayModel.hideDOMNodeHighlight(SDK.TargetManager.TargetManager.instance());\
        }\
        this.performUpdate();\
      },\
      onTouchCancel: (cancelEvent: TouchEvent): void => {\
        const current = this.#touchDrag;\
        if (current \&\& this.#findTouch(cancelEvent.changedTouches, current.touchId)) {\
          this.#endTouchDrag(/* update= */ true);\
        }\
      },\
      onContextMenu: (contextEvent: Event): void => {\
        if (!this.#touchDrag) {\
          return;\
        }\
        contextEvent.preventDefault();\
        contextEvent.stopImmediatePropagation();\
      },\
    };\
\
    this.#touchDrag = state;\
    state.timer = window.setTimeout(() => {\
      const current = this.#touchDrag;\
      if (!current || current.touchId !== firstTouch.identifier || current.active) {\
        return;\
      }\
      // Alice patch start 0094\
      event.preventDefault();\
      (event.target instanceof Node ? event.target.getComponentSelection() : null)?.removeAllRanges();\
      // Alice patch end 0094\
      if (!this.onDragStart(node, event)) {\
        this.#endTouchDrag(/* update= */ true);\
        return;\
      }\
      current.timer = 0;\
      current.active = true;\
      current.sourceRow.classList.add("alice-touch-dragging");\
    }, DOMTreeWidget.TOUCH_DRAG_DELAY_MS);\
\
    document.addEventListener("touchmove", state.onTouchMove, {capture: true, passive: false});\
    document.addEventListener("touchend", state.onTouchEnd, true);\
    document.addEventListener("touchcancel", state.onTouchCancel, true);\
    document.addEventListener("contextmenu", state.onContextMenu, true);\
  }\
\
  #findTouch(touches: TouchList, identifier: number): Touch|null {\
    for (let i = 0; i < touches.length; i++) {\
      const touch = touches.item(i);\
      if (touch?.identifier === identifier) {\
        return touch;\
      }\
    }\
    return null;\
  }\
\
  #findScrollableParent(element: HTMLElement): HTMLElement|null {\
    let current: HTMLElement|null = element;\
    while (current) {\
      const overflowY = window.getComputedStyle(current).overflowY;\
      if ((overflowY === "auto" || overflowY === "scroll" || overflowY === "overlay") \&\&\
          current.scrollHeight > current.clientHeight) {\
        return current;\
      }\
      const parent = current.parentElementOrShadowHost();\
      if (!(parent instanceof HTMLElement)) {\
        return null;\
      }\
      current = parent;\
    }\
    return null;\
  }\
\
  #endTouchDrag(update: boolean): void {\
    const state = this.#touchDrag;\
    if (!state) {\
      return;\
    }\
    if (state.timer) {\
      window.clearTimeout(state.timer);\
    }\
    document.removeEventListener("touchmove", state.onTouchMove, true);\
    document.removeEventListener("touchend", state.onTouchEnd, true);\
    document.removeEventListener("touchcancel", state.onTouchCancel, true);\
    document.removeEventListener("contextmenu", state.onContextMenu, true);\
    state.sourceRow.classList.remove("alice-touch-dragging");\
    state.targetRow?.classList.remove("elements-drag-over");\
    this.#touchDrag = null;\
    this.#draggedNode = null;\
    this.#dragOverNode = null;\
    if (update) {\
      this.performUpdate();\
    }\
  }\
\
  #touchDragTargetAt(clientX: number, clientY: number):\
      {node: SDK.DOMModel.DOMNode, isClosingTag: boolean, row: HTMLElement}|null {\
    const root = this.contentElement.getRootNode();\
    if (!(root instanceof Document || root instanceof ShadowRoot)) {\
      return null;\
    }\
    const pointNode = UI.UIUtils.deepElementFromPoint(root, clientX, clientY);\
    const element = pointNode instanceof Element ? pointNode : pointNode?.parentElement;\
    const rowElement = element?.closest(`li[role="treeitem"]`);\
    const row = rowElement instanceof HTMLElement ? rowElement : null;\
    if (!row) {\
      return null;\
    }\
    const {node, widget} = getElementsTreeWidgetAndNode(row);\
    if (!node || !widget) {\
      return null;\
    }\
    return {node, isClosingTag: widget.isClosingTag, row};\
  }\
  // Alice patch end 0094\
' "$path1"

# 6) 监听器只安装一次，但每次渲染都更新到最新的 ViewInput。
sed -i '/^function isMaxDepthReached(/i\
// Alice patch start 0094\
const touchDragStartEntries = new WeakMap<EventTarget, {\
  input: ViewInput,\
  handler: (event: Event) => void,\
}>();\
// Alice patch end 0094\
\
' "$path1"

sed -i '/^  \/\/ clang-format on$/i\
  // Alice patch start 0094\
  const treeElement = target.querySelector<HTMLElement>("devtools-tree");\
  const touchEventRoot = treeElement?.shadowRoot ?? treeElement;\
  const treeRoot = touchEventRoot instanceof ShadowRoot ?\
      touchEventRoot : touchEventRoot?.getRootNode();\
  if (treeElement \&\& touchEventRoot \&\&\
      (treeRoot instanceof Document || treeRoot instanceof ShadowRoot)) {\
    const existingEntry = touchDragStartEntries.get(touchEventRoot);\
    if (existingEntry) {\
      existingEntry.input = input;\
    } else {\
      const handler = (event: Event): void => {\
        if (!(event instanceof TouchEvent)) {\
          return;\
        }\
        const entry = touchDragStartEntries.get(touchEventRoot);\
        const touch = event.changedTouches.item(0);\
        if (!entry || !touch) {\
          return;\
        }\
        const pointNode = UI.UIUtils.deepElementFromPoint(treeRoot, touch.clientX, touch.clientY);\
        const element = pointNode instanceof Element ? pointNode : pointNode?.parentElement;\
        const rowElement = element?.closest(`li[role="treeitem"]`);\
        const row = rowElement instanceof HTMLElement ? rowElement : null;\
        if (!row) {\
          return;\
        }\
        const {node, widget} = getElementsTreeWidgetAndNode(row);\
        if (node \&\& widget) {\
          entry.input.onTouchDragStart(node, widget.isClosingTag, row, event);\
        }\
      };\
      touchEventRoot.addEventListener("touchstart", handler, {capture: true, passive: false});\
      touchDragStartEntries.set(touchEventRoot, {input, handler});\
    }\
  }\
  // Alice patch end 0094\
' "$path1"

# 7) 长按进入拖动后给源节点一个弱化反馈。
sed -i '/^\.tree-outline-disclosure li {$/i\
/* Alice patch start 0094 */\
.tree-outline-disclosure li.alice-touch-dragging > devtools-widget {\
  opacity: 55%;\
}\
\
.tree-outline-disclosure li.alice-touch-draggable {\
  touch-action: none;\
  -webkit-touch-callout: none;\
  -webkit-user-select: none;\
  user-select: none;\
}\
/* Alice patch end 0094 */\
' "$path2"
