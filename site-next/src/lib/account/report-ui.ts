// The app's report sheet (report_content_sheet.dart) as a dialog: a
// reason, optional details, Send report. Its words, word for word.
import { el } from './catalogue';
import { REPORT_REASONS, reportContent, type ReportContent } from './discover';
import { toast } from './venue-page';

export function openReport(userId: string, type: ReportContent, contentId: string): void {
  const dialog = el('dialog', 'dc-report');
  const form = el('form');
  form.method = 'dialog';
  const set = el('fieldset');
  set.append(el('legend', 'sr-only', 'Reason'));
  REPORT_REASONS.forEach((r, i) => {
    const label = el('label');
    const input = el('input');
    input.type = 'radio';
    input.name = 'reason';
    input.value = r.value;
    input.checked = i === 0;
    label.append(input, r.label);
    set.append(label);
  });
  const details = el('textarea');
  details.placeholder = 'Add details (optional)';
  details.maxLength = 1000;
  const error = el('p', 'notice error', 'Could not send this report. Please try again.');
  error.hidden = true;
  const cancel = el('button', 'button quiet', 'Cancel');
  cancel.type = 'button';
  const send = el('button', 'pill solid', 'Send report');
  send.type = 'submit';
  const actions = el('div', 'actions');
  actions.append(cancel, send);
  form.append(el('h2', undefined, 'Report'), el('p', undefined, 'Tell us what’s wrong. We review every report by hand.'), set, details, error, actions);
  dialog.append(form);
  document.body.append(dialog);
  cancel.addEventListener('click', () => dialog.close());
  dialog.addEventListener('close', () => dialog.remove());
  form.addEventListener('submit', async (e) => {
    e.preventDefault();
    send.disabled = true;
    error.hidden = true;
    try {
      const reason = (form.querySelector('input[name=reason]:checked') as HTMLInputElement).value;
      await reportContent(userId, type, contentId, reason, details.value);
      dialog.close();
      toast('Received. We’ll look into it within 24 hours.');
    } catch {
      error.hidden = false;
      send.disabled = false;
    }
  });
  dialog.showModal();
}

/** A quiet "Report" link that opens the dialog. */
export function reportButton(userId: string, type: ReportContent, contentId: string, label = 'Report'): HTMLButtonElement {
  const b = el('button', 'dc-report-link', label);
  b.type = 'button';
  b.addEventListener('click', () => openReport(userId, type, contentId));
  return b;
}
