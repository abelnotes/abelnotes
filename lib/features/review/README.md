# Play in-app review

Only in `ABEL_DIST=play` builds on Android (`ReviewPrompter.app` is null
everywhere else, and the FOSS build replaces `in_app_review` with a stub).

## When

Right after the user leaves the editor and its save has landed
(`untilClosed` in `lib/ui/services/notebook_opener.dart`): the library is on
screen and nothing is being written. Never during writing, never on first run.

All of these must hold (`ReviewPolicy`):

- the app was used on at least 5 distinct days;
- at least 15 editor sessions in which the user drew strokes
  (`CanvasNotifier.strokesCommitted` grew during the session);
- the first launch was at least 7 days ago;
- no crash and no sync error in this run (`SessionHealth`, set by the crash
  handlers, by `syncErrorText` and when the editor shows a sync failure);
- the last request was at least 120 days ago, and fewer than 3 requests ever.

Counters live in shared_preferences under `review_*`. The request is
recorded before it is made, so a failing call is not retried at once.

## How

`InAppReview.requestReview()` directly. No "Do you like the app?" pre-prompt:
Google Play policy forbids gating the review on a positive answer. Google
decides whether the sheet actually appears (quota), so a request may show
nothing; that is expected.

Settings > About shows "Rate on Google Play" (`openStoreListing`) in Play
builds only.
