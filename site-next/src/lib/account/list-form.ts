// Opens the dialogs of components/account/ListForm.astro. Each resolves
// once the dialog closes; onSubmit runs while it is open, so an error
// shows in the dialog and the member can try again.
import { TITLE_MAX, type Visibility } from './lists';

export interface ListValues { title: string; description: string; visibility: Visibility }

export function openListForm(
  opts: { mode: 'new' | 'edit'; initial?: Partial<ListValues> },
  onSubmit: (v: ListValues) => Promise<void>,
): Promise<void> {
  const dialog = document.querySelector<HTMLDialogElement>('[data-list-form]')!;
  const form = dialog.querySelector('form')!;
  const error = dialog.querySelector<HTMLElement>('[data-lf-error]')!;
  const submit = dialog.querySelector<HTMLButtonElement>('[data-lf-submit]')!;
  dialog.querySelector('[data-list-form-title]')!.textContent = opts.mode === 'new' ? 'New list' : 'Edit list';
  submit.textContent = opts.mode === 'new' ? 'Make list' : 'Save';
  (form.elements.namedItem('title') as HTMLInputElement).value = opts.initial?.title ?? '';
  (form.elements.namedItem('description') as HTMLTextAreaElement).value = opts.initial?.description ?? '';
  const vis = opts.initial?.visibility ?? 'private';
  form.querySelectorAll<HTMLInputElement>('input[name="visibility"]').forEach((r) => { r.checked = r.value === vis; });
  error.hidden = true;
  submit.disabled = false;

  return new Promise((resolve) => {
    const onSubmitEvent = async (e: Event) => {
      e.preventDefault();
      const title = (form.elements.namedItem('title') as HTMLInputElement).value.trim();
      if (!title) { error.textContent = 'Give the list a name.'; error.hidden = false; return; }
      if (title.length > TITLE_MAX) return;
      const visibility = (form.querySelector<HTMLInputElement>('input[name="visibility"]:checked')?.value ?? 'private') as Visibility;
      submit.disabled = true;
      error.hidden = true;
      try {
        await onSubmit({ title, description: (form.elements.namedItem('description') as HTMLTextAreaElement).value, visibility });
        dialog.close();
      } catch (x) {
        error.textContent = x instanceof Error ? x.message : 'Something went wrong. Please try again.';
        error.hidden = false;
        submit.disabled = false;
      }
    };
    const cancel = () => dialog.close();
    form.addEventListener('submit', onSubmitEvent);
    dialog.querySelector('[data-lf-cancel]')!.addEventListener('click', cancel);
    dialog.addEventListener('close', () => {
      form.removeEventListener('submit', onSubmitEvent);
      dialog.querySelector('[data-lf-cancel]')!.removeEventListener('click', cancel);
      resolve();
    }, { once: true });
    dialog.showModal();
  });
}

export function openNoteForm(initial: string | null, onSubmit: (note: string) => Promise<void>): Promise<void> {
  const dialog = document.querySelector<HTMLDialogElement>('[data-note-form]')!;
  const form = dialog.querySelector('form')!;
  const error = dialog.querySelector<HTMLElement>('[data-nf-error]')!;
  const field = form.elements.namedItem('note') as HTMLTextAreaElement;
  field.value = initial ?? '';
  error.hidden = true;
  return new Promise((resolve) => {
    const onSubmitEvent = async (e: Event) => {
      e.preventDefault();
      try {
        await onSubmit(field.value);
        dialog.close();
      } catch (x) {
        error.textContent = x instanceof Error ? x.message : 'Something went wrong. Please try again.';
        error.hidden = false;
      }
    };
    const cancel = () => dialog.close();
    form.addEventListener('submit', onSubmitEvent);
    dialog.querySelector('[data-nf-cancel]')!.addEventListener('click', cancel);
    dialog.addEventListener('close', () => {
      form.removeEventListener('submit', onSubmitEvent);
      dialog.querySelector('[data-nf-cancel]')!.removeEventListener('click', cancel);
      resolve();
    }, { once: true });
    dialog.showModal();
  });
}
