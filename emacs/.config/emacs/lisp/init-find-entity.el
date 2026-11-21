;;; init-find-entity.el --- unified search/create across all entities -*- lexical-binding: t; -*-

;;; Commentary:
;; `prilepp/find-entity' (C-c n) replaces the old collection of per-entity
;; top-level shortcuts (actions/projects/areas/goals/vision/life/zettel/
;; literature/person/agenda/routine/someday/waiting/reference/heading) with one `consult--multi'
;; prompt: each entity type is its own source with a group heading (shown
;; in the completion list) and a narrow key. Selecting an existing name
;; opens/jumps to it; typing a name that doesn't exist yet creates it —
;; narrow to a specific type first (its key + space) to control which type
;; a brand-new name becomes, exactly like `consult-buffer' (`b SPC name').
;; Without narrowing, a new name defaults to a Zettel in the slipbox
;; (Zettel is the `:default' source).
;; Journal (`C-c j') stays separate: it isn't a named collection, so it
;; doesn't fit this find-or-create-by-name model.
;;
;; While in the C-c n minibuffer, RET runs the source's normal :action.
;; Alternatively: `C-i' inserts an org link to the highlighted candidate at
;; point (wherever C-c n was invoked from) instead of opening it; `C-c'
;; copies that same link to the kill ring. Both read the candidate via
;; `vertico--candidate' and decode which source it belongs to via
;; Consult's own `consult--multi-source'/`consult--tofu-strip' (the same
;; helpers `consult--multi' itself uses), then `throw' out of the
;; `consult--multi' call before its normal :action/:new post-processing
;; runs, so only the insert/copy happens — never also an open.
;;
;; `M-A' archives the highlighted candidate instead (after confirmation,
;; via a nested minibuffer — `enable-recursive-minibuffers' is allowed
;; just for this command) — only for a candidate from a GTD list type
;; source (the ones carrying :slug) — by moving its file to the
;; mirrored archive path via the same `prilepp/gtd-list--move-file'
;; that `C-c a a' uses. It then relaunches the picker the same way
;; `M-a' (toggle-archived) does, preserving the current input/narrowing,
;; so the list reflects the now-archived entry; declining the
;; confirmation leaves the picker untouched. Several candidates can
;; still be archived one after another, each confirmed and relaunched
;; in turn.
;;
;; Each source's group heading is prefixed "L " or "E ": "L" (List) for
;; sources holding a running list of items a user keeps adding to
;; (every GTD list type, plus Someday/Tickler/Waiting); "E" (Entity)
;; for sources that pick one atomic, named thing (Zettel, Literature,
;; Person, Routine, Heading). This is cosmetic only — plain text
;; prepended to each source's :name — since `consult--multi' routes
;; its per-source :annotate return value through `consult--annotate-align'
;; (string-only, right-aligned), so a left-hand prefix on individual
;; candidates isn't available; the group heading is the only place
;; this marker can go.
;;
;; Archived GTD entries are hidden by default; `M-a' shows/hides them.
;; `consult--multi' builds each source's candidate list once, up front,
;; so there's no live refresh on a keypress — `M-a' instead throws the
;; current input and narrowing (`consult--narrow', the minibuffer-local
;; variable Consult's own narrowing commands set) out of the
;; `consult--multi' call (same throw mechanism as insert/copy/archive)
;; and `prilepp/find-entity' relaunches itself with that input and
;; narrowing restored via `:initial'/`:initial-narrow', and the
;; archived-visibility flag flipped. `M-A' (archive) reuses the same
;; relaunch, so the view after archiving one candidate is the same
;; view as before, just with that entry now reflected as archived.

;;; Code:

(require 'init-gtd-list-types)
(require 'init-gtd-list-archive)

(defun prilepp/org-roam-node-by-title (title)
  "Return the org-roam node with TITLE, or nil."
  (seq-find (lambda (nd) (equal (org-roam-node-title nd) title))
            (org-roam-node-list)))

(defun prilepp/heading--candidates ()
  "Return an alist of (TARGET-NAME . (FILE . POS)) for every heading across
`org-refile-targets' (the same target set `org-refile-get-location' searches)."
  (mapcar (lambda (tgt) (cons (nth 0 tgt) (cons (nth 1 tgt) (nth 3 tgt))))
          (org-refile-get-targets)))

(defun prilepp/heading--jump (loc)
  "Jump to the heading at LOC (a (FILE . POS) cons), widening and showing the entry."
  (find-file (car loc))
  (widen)
  (goto-char (cdr loc))
  (org-back-to-heading t)
  (org-show-entry))

(defun prilepp/heading--link (loc)
  "Return an `id:' link to the heading at LOC (a (FILE . POS) cons)."
  (with-current-buffer (find-file-noselect (car loc))
    (save-excursion
      (goto-char (cdr loc))
      (let ((id (org-id-get-create))
            (desc (org-get-heading t t t t)))
        (format "[[id:%s][%s]]" id desc)))))

(defvar prilepp/find-entity--sources nil
  "Vector of the sources used by the in-progress `prilepp/find-entity' call.")

(defun prilepp/find-entity--resolve-candidate ()
  "Return (NAME . SRC) for the highlighted `prilepp/find-entity' candidate,
or signal `user-error' if nothing selectable is highlighted."
  (let ((cand (vertico--candidate)))
    (if (and cand (not (string-blank-p cand))
             (consult--tofu-p (aref cand (1- (length cand)))))
        (cons (consult--tofu-strip cand)
              (consult--multi-source prilepp/find-entity--sources cand))
      (user-error "Erst mit RET anlegen, dann C-c n erneut für den Link"))))

(defun prilepp/find-entity--act (kind)
  "Throw the highlighted candidate plus KIND (`insert' or `copy') out of
the enclosing `prilepp/find-entity' call."
  (let ((resolved (prilepp/find-entity--resolve-candidate)))
    (throw 'prilepp-find-entity (list kind (car resolved) (cdr resolved)))))

(defun prilepp/find-entity-insert ()
  "Insert a link to the highlighted `prilepp/find-entity' candidate at point."
  (interactive)
  (prilepp/find-entity--act 'insert))

(defun prilepp/find-entity-copy ()
  "Copy a link to the highlighted `prilepp/find-entity' candidate."
  (interactive)
  (prilepp/find-entity--act 'copy))

(defun prilepp/find-entity-archive ()
  "Archive the highlighted `prilepp/find-entity' candidate (if it belongs
to a GTD list type) after confirmation.
On confirmation, moves the file and then throws out of the enclosing
`consult--multi' call so `prilepp/find-entity' relaunches itself (same
mechanism as `prilepp/find-entity--toggle-archived'), preserving the
current input/narrowing — the only way to make the freshly archived
state show up, since `consult--multi' otherwise builds its candidate
list once, up front. Declining the confirmation leaves the picker
untouched, since nothing changed."
  (interactive)
  (let* ((resolved (prilepp/find-entity--resolve-candidate))
         (name (car resolved))
         (slug (plist-get (cdr resolved) :slug)))
    (unless slug
      (user-error "Dieser Eintragstyp kann nicht archiviert werden"))
    (let* ((directory-var (plist-get (alist-get slug prilepp/gtd-list-types) :directory-var))
           (entries (prilepp/gtd-list-entries slug))
           (entry-name (prilepp/gtd-list-entry-name name entries))
           (active-path (expand-file-name (concat entry-name ".org") (symbol-value directory-var)))
           (archive-path (prilepp/archive-path active-path)))
      (if (y-or-n-p (format "\"%s\" archivieren? " entry-name))
          (progn
            (prilepp/gtd-list--move-file active-path archive-path)
            (message "Archived \"%s\"" entry-name)
            (throw 'prilepp-find-entity
                   (list 'archived (minibuffer-contents) consult--narrow)))
        (message "Abgebrochen")))))

;; `y-or-n-p' itself reads from a (nested) minibuffer; allow that while
;; the `prilepp/find-entity' minibuffer is still active.
(put 'prilepp/find-entity-archive 'enable-recursive-minibuffers t)

(defun prilepp/entity-sources--gtd-list (name narrow slug &optional show-archived)
  "Return a `consult--multi' source NAME (narrow key NARROW) for GTD list SLUG.
Candidates are entry labels (file titles); an unknown typed label is a
new entry name. Archived entries are only included when SHOW-ARCHIVED
is non-nil. The group heading is prefixed \"L \" (List): every GTD list
type holds a running list of items (actions, next steps, ...) rather
than a single atomic entity. See `prilepp/entity-sources' Commentary."
  (let* ((ensure-fn (plist-get (alist-get slug prilepp/gtd-list-types) :ensure-fn))
         (entries (prilepp/gtd-list-entries slug show-archived))
         (archived (prilepp/gtd-list-archived-names slug))
         (resolve (lambda (label)
                    (or (assoc label entries) (list label label label))))
         (open (lambda (label)
                 (find-file (funcall ensure-fn (nth 1 (funcall resolve label)))))))
    `(:name ,(concat "L " name) :narrow ,narrow :slug ,slug
      :items ,(mapcar #'car entries)
      :annotate ,(lambda (label)
                   (when (member (nth 1 (funcall resolve label)) archived)
                     (propertize " (archiviert)" 'face 'completions-annotations)))
      :action ,open
      :new ,open
      :link ,(lambda (label)
               (let ((entry (funcall resolve label)))
                 (format "[[file:%s][%s]]"
                         (funcall ensure-fn (nth 1 entry)) (nth 2 entry)))))))

(defun prilepp/entity-sources (&optional show-archived)
  "Return the list of `consult--multi' sources used by `prilepp/find-entity'
and `prilepp/read-entity-link'. Archived GTD-list entries are only
included when SHOW-ARCHIVED is non-nil."
  (list
           (prilepp/entity-sources--gtd-list "Action" ?0 'actions show-archived)
           (prilepp/entity-sources--gtd-list "Project" ?1 'proj show-archived)
           (prilepp/entity-sources--gtd-list "Area" ?2 'aor show-archived)
           (prilepp/entity-sources--gtd-list "Goal" ?3 'goals show-archived)
           (prilepp/entity-sources--gtd-list "Vision" ?4 'vision show-archived)
           (prilepp/entity-sources--gtd-list "Life" ?5 'life show-archived)
           (prilepp/entity-sources--gtd-list "Agenda" ?a 'agendas show-archived)
           (prilepp/entity-sources--gtd-list "Reference" ?f 'reference show-archived)
           `(:name "E Zettel" :narrow ?z :default t
             :items ,(lambda ()
                       (mapcar #'org-roam-node-title
                               (seq-remove #'org-roam-node-refs (org-roam-node-list))))
             :action ,(lambda (n) (org-roam-node-visit (prilepp/org-roam-node-by-title n)))
             :new ,(lambda (n) (org-roam-capture- :node (org-roam-node-create :title n)))
             :link ,(lambda (n) (format "[[id:%s][%s]]"
                                        (org-roam-node-id (prilepp/org-roam-node-by-title n)) n)))
           `(:name "E Literature" :narrow ?l
             :items ,(lambda ()
                       (mapcar #'org-roam-node-title
                               (seq-filter #'org-roam-node-refs (org-roam-node-list))))
             :action ,(lambda (n) (org-roam-node-visit (prilepp/org-roam-node-by-title n)))
             :link ,(lambda (n) (format "[[id:%s][%s]]"
                                        (org-roam-node-id (prilepp/org-roam-node-by-title n)) n)))
           `(:name "E Person" :narrow ?p
             :items ,(lambda () (mapcar #'car (prilepp/vcf-candidates)))
             :action ,#'prilepp/new-person-note-for
             :new ,#'prilepp/new-person-note-for
             :link ,(lambda (n) (format "[[file:%s][%s]]" (prilepp/person-ensure-file n) n)))
           `(:name "E Routine" :narrow ?r
             :items ,(lambda () (mapcar #'car (prilepp/routine--candidates)))
             :action ,(lambda (n) (prilepp/routine-jump (cdr (assoc n (prilepp/routine--candidates)))))
             :new ,#'prilepp/routine-insert-new
             :link ,(lambda (n)
                      (let* ((marker (cdr (assoc n (prilepp/routine--candidates))))
                             (id (with-current-buffer (marker-buffer marker)
                                   (save-excursion (goto-char marker) (org-id-get-create)))))
                        (format "[[id:%s][%s]]" id n))))
           `(:name "L Someday" :narrow ?s
             :items ,(lambda () '("Someday"))
             :action ,(lambda (_n) (my/edit-someday-file))
             :new ,(lambda (_n) (my/edit-someday-file))
             :link ,(lambda (_n) (format "[[file:%s][%s]]" (expand-file-name "someday.org" prilepp/notes-directory) "Someday")))
           `(:name "L Waiting" :narrow ?w
             :items ,(lambda () '("Waiting"))
             :action ,(lambda (_n) (my/edit-waiting-for-file))
             :new ,(lambda (_n) (my/edit-waiting-for-file))
             :link ,(lambda (_n) (format "[[file:%s][%s]]" (expand-file-name "waiting-for.org" prilepp/notes-directory) "Waiting")))
           `(:name "L Tickler" :narrow ?t
             :items ,(lambda () '("Tickler"))
             :action ,(lambda (_n) (find-file (prilepp/tickler-ensure-file)))
             :new ,(lambda (_n) (find-file (prilepp/tickler-ensure-file)))
             :link ,(lambda (_n) (format "[[file:%s][%s]]" (prilepp/tickler-ensure-file) "Tickler")))
           `(:name "E Heading" :narrow ?h
             :items ,(lambda () (mapcar #'car (prilepp/heading--candidates)))
             :action ,(lambda (n) (prilepp/heading--jump (cdr (assoc n (prilepp/heading--candidates)))))
             :link ,(lambda (n) (prilepp/heading--link (cdr (assoc n (prilepp/heading--candidates))))))))

(defun prilepp/find-entity--toggle-archived ()
  "Throw the current minibuffer input and narrowing out of the enclosing
`prilepp/find-entity' call, to relaunch it with archived GTD entries
shown/hidden."
  (interactive)
  (throw 'prilepp-find-entity (list 'toggle-archived (minibuffer-contents) consult--narrow)))

(defun prilepp/find-entity (&optional initial show-archived initial-narrow)
  "Search or create across all named entities.
RET opens/jumps to the selection. `C-i' inserts a link to it at point
instead; `C-c' copies that link; `M-A' archives it (GTD list types
only, after confirmation). Archived GTD entries (actions, projects,
areas, goals, vision, life, agendas, reference) are hidden by
default; `M-a' toggles showing them. See the Commentary above for
details."
  (interactive)
  (let* ((sources (prilepp/entity-sources show-archived))
         (prilepp/find-entity--sources (vconcat sources))
         (keymap (let ((m (make-sparse-keymap)))
                   (define-key m (kbd "C-i") #'prilepp/find-entity-insert)
                   (define-key m (kbd "C-c") #'prilepp/find-entity-copy)
                   (define-key m (kbd "M-a") #'prilepp/find-entity--toggle-archived)
                   (define-key m (kbd "M-A") #'prilepp/find-entity-archive)
                   m))
         (result (catch 'prilepp-find-entity
                   (list 'normal (consult--multi sources :keymap keymap :initial initial
                                                  :initial-narrow initial-narrow)))))
    (pcase result
      (`(insert ,name ,src) (insert (funcall (plist-get src :link) name)))
      (`(copy ,name ,src)
       (let ((link (funcall (plist-get src :link) name)))
         (kill-new link)
         (message "Kopiert: %s" link)))
      (`(toggle-archived ,input ,narrow)
       (prilepp/find-entity input (not show-archived) narrow))
      (`(archived ,input ,narrow)
       (prilepp/find-entity input show-archived narrow)))))

(global-set-key (kbd "C-c n") #'prilepp/find-entity)
(which-key-add-key-based-replacements
  "C-c n" "nodes")

(defun prilepp/read-entity-link (prompt)
  "Prompt across all entities (like `prilepp/find-entity') and return an
org link string for the pick, without opening/visiting anything. Only
existing entities can be selected — type a new name to create it first
via `prilepp/find-entity', then call this again."
  (let* ((sources (prilepp/entity-sources))
         (vec (vconcat sources))
         (keymap (let ((m (make-sparse-keymap)))
                   (define-key m (kbd "RET")
                     (lambda ()
                       (interactive)
                       (let ((cand (vertico--candidate)))
                         (if (and cand (not (string-blank-p cand))
                                  (consult--tofu-p (aref cand (1- (length cand)))))
                             (throw 'prilepp-read-entity-link
                                    (cons (consult--tofu-strip cand)
                                          (consult--multi-source vec cand)))
                           (user-error "Bitte eine bestehende Entität auswählen")))))
                   m))
         (result (catch 'prilepp-read-entity-link
                   (consult--multi sources :keymap keymap :prompt prompt)
                   nil)))
    (unless result (user-error "Kein Ziel ausgewählt"))
    (funcall (plist-get (cdr result) :link) (car result))))

(defun prilepp/waiting-for-prompt ()
  "When a heading in an actions or project file is set to WAITING, prompt
for an entity to link to (\"what is this waiting on\") and store it as
the WAITING_FOR property."
  (when (and (equal org-state "WAITING")
             buffer-file-name
             (or (file-in-directory-p buffer-file-name (expand-file-name prilepp/actions-directory))
                 (file-in-directory-p buffer-file-name (expand-file-name prilepp/proj-directory))))
    (org-entry-put (point) "WAITING_FOR" (prilepp/read-entity-link "Worauf wird gewartet: "))))

(add-hook 'org-after-todo-state-change-hook #'prilepp/waiting-for-prompt)

(provide 'init-find-entity)
;;; init-find-entity.el ends here
