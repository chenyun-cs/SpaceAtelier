/**
 * 撤销 / 重做历史栈。
 * 栈内保存的是物件列表的 JSON 快照（before 状态），与业务逻辑解耦，便于单元测试。
 */
export class HistoryManager {
  private undoStack: string[] = [];
  private redoStack: string[] = [];
  private limit: number;

  constructor(limit: number = 50) {
    this.limit = limit;
  }

  /** 记录一次修改前的快照，同时清空重做栈 */
  record(beforeJson: string): void {
    this.undoStack.push(beforeJson);
    if (this.undoStack.length > this.limit) {
      this.undoStack.shift();
    }
    this.redoStack = [];
  }

  /** 撤销：传入当前快照，返回上一份快照；无可撤销时返回 null */
  undo(currentJson: string): string | null {
    if (this.undoStack.length === 0) {
      return null;
    }
    const prev = this.undoStack.pop();
    if (prev === undefined) {
      return null;
    }
    this.redoStack.push(currentJson);
    return prev;
  }

  /** 重做：传入当前快照，返回下一份快照；无可重做时返回 null */
  redo(currentJson: string): string | null {
    if (this.redoStack.length === 0) {
      return null;
    }
    const next = this.redoStack.pop();
    if (next === undefined) {
      return null;
    }
    this.undoStack.push(currentJson);
    return next;
  }

  canUndo(): boolean {
    return this.undoStack.length > 0;
  }

  canRedo(): boolean {
    return this.redoStack.length > 0;
  }

  undoDepth(): number {
    return this.undoStack.length;
  }

  redoDepth(): number {
    return this.redoStack.length;
  }

  clear(): void {
    this.undoStack = [];
    this.redoStack = [];
  }
}