import type { TranslationKey } from '@betteroffice/docx-i18n';
import { toast } from 'sonner';
import { docxCommandController } from '../../commands/createDocxCommandStore';
import type { DocxCommandResult, DocxCommandStore } from '../../commands/types';

let modality: 'pointer' | 'keyboard' = 'pointer';
let tracking = false;

function track(): void {
  if (tracking || typeof document === 'undefined') return;
  tracking = true;
  const pointer = () => {
    modality = 'pointer';
  };
  document.addEventListener('pointerdown', pointer, true);
  document.addEventListener('mousedown', pointer, true);
  document.addEventListener(
    'keydown',
    () => {
      modality = 'keyboard';
    },
    true
  );
}

track();

/**
 * Returns focus to the document after a pointer choice in a control that took
 * focus, such as a select. Keyboard choices and opened dialogs keep focus.
 */
export function restoreFocusAfterPointer(store: DocxCommandStore, result: DocxCommandResult): void {
  track();
  if (modality !== 'pointer' || (result.ok && result.status === 'opened')) return;
  requestAnimationFrame(() => docxCommandController(store)?.focusEditor());
}

/** Says why a table command was refused while suggesting; the menus cannot tell before it runs. */
export function notifySuggestionRefused(result: DocxCommandResult, t: (key: TranslationKey) => string): void {
  if (!result.ok && result.failure.code === 'suggesting-unsupported') toast(t('commands.reasons.suggestingUnsupported'));
}

/** Returns focus to the document, as after committing a font size. */
export function restoreEditorFocus(store: DocxCommandStore): void {
  requestAnimationFrame(() => docxCommandController(store)?.focusEditor());
}
