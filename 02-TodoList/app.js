/*
 * 할 일 관리 앱
 * file://로 열어도 동작하도록 ES 모듈이 아닌 일반 스크립트로 로드한다.
 * 저장되는 데이터 변경은 모두 commit()을 거친다: 상태 변경 → save() → render()
 */
(function () {
  'use strict';

  var KEYS = {
    todos: 'todoApp.v1.todos', backup: 'todoApp.v1.todos.backup',
    filter: 'todoApp.v1.filter', lastCategory: 'todoApp.v1.lastCategory'
  };
  var CATEGORIES = ['work', 'personal', 'study'];
  var FILTERS = ['all'].concat(CATEGORIES);
  var LABELS = { work: '업무', personal: '개인', study: '공부' };
  var MAX_LENGTH = 100;
  var UNDO_MS = 5000;

  // 저장되는 앱 상태
  var state = { todos: [], filter: 'all', lastCategory: 'work' };
  // localStorage를 쓸 수 없으면 false → 메모리에서만 동작하고 "저장되지 않습니다" 안내 표시
  var storageOk = true;
  // 저장하지 않는 화면 전용 상태 (바뀌면 render()만 호출)
  var ui = { editingId: null, draft: null, focus: null, undo: null, timer: null };

  var byId = function (id) { return document.getElementById(id); };
  var el = {
    today: byId('today'), warning: byId('storage-warning'),
    bar: document.querySelector('.progress-bar'), fill: byId('progress-fill'),
    progressText: byId('progress-text'), celebrate: byId('celebrate'),
    minis: document.querySelectorAll('.mini[data-category]'),
    form: byId('add-form'), input: byId('todo-input'),
    filters: byId('filters'), tabs: document.querySelectorAll('.filter-tab'),
    list: byId('todo-list'), empty: byId('empty-state'), clear: byId('clear-completed'),
    toast: byId('toast'), toastMessage: byId('toast-message'), toastUndo: byId('toast-undo'),
    itemTpl: byId('todo-item-template'), editTpl: byId('todo-edit-template')
  };

  /* ===== 유틸 ===== */

  // 고유 id. randomUUID를 못 쓰면 시간+난수로 대체
  function newId() {
    try {
      if (window.crypto && crypto.randomUUID) return crypto.randomUUID();
    } catch (e) { /* 비보안 컨텍스트 등 → 아래 대체 */ }
    return Date.now().toString(36) + '-' + Math.random().toString(36).slice(2, 10);
  }

  // 앞뒤 공백 제거 후 1~100자면 그 문자열, 아니면 null
  function cleanText(text) {
    var t = typeof text === 'string' ? text.trim() : '';
    return t.length >= 1 && t.length <= MAX_LENGTH ? t : null;
  }

  // 허용된 카테고리 값인지
  function isCategory(v) { return CATEGORIES.indexOf(v) !== -1; }

  // id로 할 일 찾기 (없으면 undefined)
  function findTodo(id) {
    return state.todos.filter(function (t) { return t.id === id; })[0];
  }

  // 저장소에서 읽은 값이 Todo 형식이면 정리해서 반환, 아니면 null
  function sanitize(raw) {
    var text = raw && cleanText(raw.text);
    if (!text || typeof raw.id !== 'string' || !raw.id || !isCategory(raw.category)) return null;
    var done = raw.completed === true;
    return {
      id: raw.id, text: text, category: raw.category, completed: done,
      createdAt: typeof raw.createdAt === 'number' ? raw.createdAt : Date.now(),
      completedAt: done && typeof raw.completedAt === 'number' ? raw.completedAt : null
    };
  }

  /* ===== 저장소 ===== */

  // 시작할 때 불러오기. 목록 JSON이 깨졌으면 원본을 백업 키에 두고 빈 목록으로 시작
  function load() {
    var raw, filter, category;
    try {
      localStorage.setItem('todoApp.v1.__test__', '1');
      localStorage.removeItem('todoApp.v1.__test__');
      raw = localStorage.getItem(KEYS.todos);
      filter = localStorage.getItem(KEYS.filter);
      category = localStorage.getItem(KEYS.lastCategory);
    } catch (e) { storageOk = false; return; }

    if (raw !== null) {
      try {
        var parsed = JSON.parse(raw);
        if (!Array.isArray(parsed)) throw new Error('not an array');
        state.todos = parsed.map(sanitize).filter(Boolean);
      } catch (e) {
        writeKey(KEYS.backup, raw);
      }
    }
    if (FILTERS.indexOf(filter) !== -1) state.filter = filter;
    if (isCategory(category)) state.lastCategory = category;
  }

  // 키 하나 쓰기. 실패(사생활 보호 모드, 용량 초과 등)하면 저장 불가로 표시
  function writeKey(key, value) {
    try { localStorage.setItem(key, value); } catch (e) { storageOk = false; }
  }

  // 상태 전체를 다시 저장
  function save() {
    if (!storageOk) return;
    writeKey(KEYS.todos, JSON.stringify(state.todos));
    writeKey(KEYS.filter, state.filter);
    writeKey(KEYS.lastCategory, state.lastCategory);
  }

  // 저장되는 상태를 바꾼 뒤 항상 호출
  function commit() { save(); render(); }

  /* ===== 상태 변경 (잘못된 입력이면 아무것도 바꾸지 않음) ===== */

  // 할 일 추가. 성공 여부 반환
  function addTodo(text, category) {
    var t = cleanText(text);
    if (!t || !isCategory(category)) return false;
    state.todos.push({ id: newId(), text: t, category: category, completed: false,
      createdAt: Date.now(), completedAt: null });
    state.lastCategory = category;
    commit();
    return true;
  }

  // 완료 토글 + completedAt 기록/삭제
  function toggleTodo(id) {
    var todo = findTodo(id);
    if (!todo) return;
    todo.completed = !todo.completed;
    todo.completedAt = todo.completed ? Date.now() : null;
    commit();
  }

  // 내용·카테고리 수정. 실제로 바뀌었으면 true
  function updateTodo(id, text, category) {
    var todo = findTodo(id), t = cleanText(text);
    if (!todo || !t || !isCategory(category) || (todo.text === t && todo.category === category)) return false;
    todo.text = t;
    todo.category = category;
    commit();
    return true;
  }

  // 조건에 맞는 할 일 삭제. 실행 취소용으로 [{ todo, index }] 반환 (없으면 null)
  function removeWhere(test) {
    var removed = [];
    state.todos = state.todos.filter(function (todo, index) {
      if (test(todo)) removed.push({ todo: todo, index: index });
      return !test(todo);
    });
    if (!removed.length) return null;
    commit();
    return removed;
  }

  // removeWhere가 돌려준 항목을 원래 위치에 되돌림 (인덱스 오름차순이라 순서대로 끼우면 됨)
  function restore(removed) {
    removed.forEach(function (r) {
      if (!findTodo(r.todo.id)) state.todos.splice(r.index, 0, r.todo);
    });
    commit();
  }

  // 필터 또는 마지막 카테고리 변경
  function setPreference(key, value) {
    if (state[key] === value) return;
    state[key] = value;
    commit();
  }

  /* ===== 계산 ===== */

  // 전체·카테고리별 { done, total, percent }. 필터와 무관하게 항상 전체 기준
  function getProgress() {
    var result = {};
    FILTERS.forEach(function (key) {
      var list = state.todos.filter(function (t) { return key === 'all' || t.category === key; });
      var done = list.filter(function (t) { return t.completed; }).length;
      result[key] = { done: done, total: list.length,
        percent: list.length ? Math.round(done / list.length * 100) : 0 };
    });
    return result;
  }

  // 현재 필터의 할 일을 정렬해서 반환 (미완료 먼저, 그 안에서는 createdAt 순)
  function getVisibleTodos() {
    return state.todos
      .filter(function (t) { return state.filter === 'all' || t.category === state.filter; })
      .sort(function (a, b) {
        return a.completed !== b.completed ? (a.completed ? 1 : -1) : a.createdAt - b.createdAt;
      });
  }

  /* ===== 렌더링 ===== */

  // 헤더에 오늘 날짜 표시 (예: 11월 18일 수요일)
  function renderDate() {
    var d = new Date();
    el.today.textContent = (d.getMonth() + 1) + '월 ' + d.getDate() + '일 ' + '일월화수목금토'[d.getDay()] + '요일';
    var pad = function (n) { return String(n).padStart(2, '0'); };
    el.today.setAttribute('datetime', d.getFullYear() + '-' + pad(d.getMonth() + 1) + '-' + pad(d.getDate()));
  }

  // 진행률 막대·문구·미니 진행률·축하 문구, 필터 탭(선택 표시 + 남은 개수) 갱신
  function renderSummary() {
    var p = getProgress(), all = p.all;
    el.fill.style.width = all.percent + '%';
    el.bar.setAttribute('aria-valuenow', all.percent);
    el.bar.setAttribute('aria-valuetext', all.done + ' / ' + all.total + ' 완료, ' + all.percent + '%');
    el.progressText.textContent = all.done + ' / ' + all.total + ' 완료 · ' + all.percent + '%';
    el.celebrate.hidden = !(all.total > 0 && all.percent === 100);
    Array.prototype.forEach.call(el.minis, function (mini) {
      var b = p[mini.dataset.category];
      mini.querySelector('.mini-fill').style.width = b.percent + '%';
      mini.querySelector('.mini-count').textContent = b.done + '/' + b.total;
    });
    Array.prototype.forEach.call(el.tabs, function (tab) {
      var key = tab.dataset.filter;
      tab.classList.toggle('is-active', key === state.filter);
      tab.setAttribute('aria-pressed', String(key === state.filter));
      tab.querySelector('.filter-count').textContent = p[key].total - p[key].done;
    });
  }

  // 항목 <li> 생성. 사용자 입력은 textContent/value/속성으로만 넣는다 (XSS 방지)
  function createItem(todo) {
    var editing = todo.id === ui.editingId;
    var li = (editing ? el.editTpl : el.itemTpl).content.firstElementChild.cloneNode(true);
    var q = function (sel) { return li.querySelector(sel); };
    li.dataset.id = todo.id;
    if (editing) {
      li.dataset.category = q('.edit-category').value = ui.draft.category;
      q('.edit-input').value = ui.draft.text;
      return li;
    }
    li.dataset.category = q('.badge').dataset.category = todo.category;
    li.classList.toggle('is-done', todo.completed);
    q('.todo-check').checked = todo.completed;
    q('.check .visually-hidden').textContent = todo.text + ' 완료';
    q('.badge').textContent = LABELS[todo.category];
    q('.todo-text').textContent = todo.text;
    q('.edit-btn').setAttribute('aria-label', todo.text + ' 수정');
    q('.delete-btn').setAttribute('aria-label', todo.text + ' 삭제');
    return li;
  }

  // 목록과 빈 상태 안내 갱신
  function renderList() {
    if (ui.editingId !== null && !findTodo(ui.editingId)) ui.editingId = ui.draft = null;
    var visible = getVisibleTodos();
    var fragment = document.createDocumentFragment();
    visible.forEach(function (todo) { fragment.appendChild(createItem(todo)); });
    el.list.textContent = '';
    el.list.appendChild(fragment);
    el.empty.hidden = visible.length > 0;
    el.empty.textContent = state.todos.length ? '이 카테고리에 할 일이 없어요' : '오늘 할 일을 추가해 보세요';
  }

  // 다시 그리면서 사라진 포커스를 { id | index, selector } 대상으로 옮김. 없으면 입력창
  function applyFocus() {
    var f = ui.focus, items = Array.prototype.slice.call(el.list.children);
    ui.focus = null;
    if (!f) return;
    var li = f.id === undefined ? items[Math.min(f.index, items.length - 1)]
      : items.filter(function (x) { return x.dataset.id === f.id; })[0];
    var target = (li && li.querySelector(f.selector)) || el.input;
    target.focus();
    if (target.classList.contains('edit-input')) target.setSelectionRange(target.value.length, target.value.length);
  }

  // 상태를 화면 전체에 반영
  function render() {
    el.warning.hidden = storageOk;
    renderSummary();
    renderList();
    applyFocus();
  }

  /* ===== 편집 · 실행 취소 ===== */

  // 편집 모드 시작. 다른 항목을 편집 중이면 먼저 저장
  function startEdit(id) {
    var todo = findTodo(id);
    if (!todo || ui.editingId === id) return;
    finishEdit(true, true);
    ui.editingId = id;
    ui.draft = { text: todo.text, category: todo.category };
    ui.focus = { id: id, selector: '.edit-input' };
    render();
  }

  // 편집 종료. save=true면 저장(빈 내용이면 원래 값 유지), silent면 포커스를 옮기지 않음
  function finishEdit(save, silent) {
    var id = ui.editingId, draft = ui.draft;
    if (id === null) return;
    ui.editingId = ui.draft = null;
    if (!silent) ui.focus = { id: id, selector: '.edit-btn' };
    if (!(save && updateTodo(id, draft.text, draft.category))) render();
  }

  // 실행 취소 토스트 표시. 새 삭제가 생기면 이전 실행 취소 기회는 사라짐
  function showUndo(message, removed) {
    ui.undo = removed;
    el.toastMessage.textContent = message;
    el.toast.hidden = false;
    startUndoTimer();
  }

  // 5초 뒤 토스트를 숨기는 타이머 (재시작 가능)
  function startUndoTimer() {
    clearTimeout(ui.timer);
    ui.timer = setTimeout(function () { ui.undo = null; el.toast.hidden = true; }, UNDO_MS);
  }

  /* ===== 이벤트 (목록·필터는 컨테이너 한 곳에서 위임 처리) ===== */

  // Enter 또는 [추가]: 추가 후 입력창을 비우고 포커스 유지
  function onSubmit(event) {
    event.preventDefault();
    var checked = el.form.querySelector('input[name="category"]:checked');
    if (addTodo(el.input.value, checked ? checked.value : state.lastCategory)) el.input.value = '';
    el.input.focus();
  }

  // 목록 버튼: 수정 / 삭제 / 저장 / 취소
  function onListClick(event) {
    var button = event.target.closest('button');
    var li = button && button.closest('.todo-item');
    if (!li) return;
    var id = li.dataset.id, cls = button.classList;
    if (cls.contains('edit-btn')) startEdit(id);
    else if (cls.contains('save-btn')) finishEdit(true);
    else if (cls.contains('cancel-btn')) finishEdit(false);
    else if (cls.contains('delete-btn')) {
      ui.focus = { index: Array.prototype.indexOf.call(el.list.children, li), selector: '.todo-check' };
      var removed = removeWhere(function (t) { return t.id === id; });
      var text = removed[0].todo.text;
      showUndo('"' + (text.length > 20 ? text.slice(0, 20) + '…' : text) + '" 삭제됨', removed);
    }
  }

  // 체크박스 토글(정렬로 자리가 바뀌어도 포커스 유지), 편집 중 카테고리 변경
  function onListChange(event) {
    var target = event.target, li = target.closest('.todo-item');
    if (target.classList.contains('todo-check')) {
      ui.focus = { id: li.dataset.id, selector: '.todo-check' };
      toggleTodo(li.dataset.id);
    } else if (target.classList.contains('edit-category') && ui.draft) {
      ui.draft.category = li.dataset.category = target.value;
    }
  }

  // 편집 중 Enter=저장(한글 조합 중 Enter는 무시), Esc=취소
  function onListKeydown(event) {
    if (ui.editingId === null || !event.target.closest('.is-editing')) return;
    var isEnter = event.key === 'Enter' && event.target.classList.contains('edit-input') &&
      !event.isComposing && event.keyCode !== 229;
    if (event.key !== 'Escape' && !isEnter) return;
    event.preventDefault();
    finishEdit(isEnter);
  }

  // 이벤트 연결
  function bindEvents() {
    el.form.addEventListener('submit', onSubmit);
    el.form.addEventListener('change', function (e) {
      if (e.target.name === 'category') setPreference('lastCategory', e.target.value);
    });
    el.filters.addEventListener('click', function (e) {
      var tab = e.target.closest('.filter-tab');
      if (!tab) return;
      finishEdit(true, true); // 편집 중이던 내용은 저장하고 필터 변경
      setPreference('filter', tab.dataset.filter);
    });
    el.list.addEventListener('click', onListClick);
    el.list.addEventListener('change', onListChange);
    el.list.addEventListener('keydown', onListKeydown);
    el.list.addEventListener('input', function (e) {
      if (e.target.classList.contains('edit-input') && ui.draft) ui.draft.text = e.target.value;
    });
    el.list.addEventListener('dblclick', function (e) {
      var text = e.target.closest('.todo-text');
      if (text) startEdit(text.closest('.todo-item').dataset.id);
    });
    el.clear.addEventListener('click', function () {
      var removed = removeWhere(function (t) { return t.completed; });
      if (removed) showUndo('완료 항목 ' + removed.length + '개를 지웠어요', removed);
    });
    // 토스트에 포커스가 있는 동안은 타이머를 멈춰 키보드로도 실행 취소할 시간을 줌
    el.toast.addEventListener('focusin', function () { clearTimeout(ui.timer); });
    el.toast.addEventListener('focusout', function () { if (ui.undo) startUndoTimer(); });
    el.toastUndo.addEventListener('click', function () {
      var removed = ui.undo;
      if (!removed) return;
      clearTimeout(ui.timer);
      ui.undo = null;
      el.toast.hidden = true;
      ui.focus = { id: removed[0].todo.id, selector: '.todo-check' };
      restore(removed);
    });
  }

  // 시작: 불러오기 → 날짜·카테고리 세그먼트 초기화 → 이벤트 연결 → 첫 렌더
  load();
  renderDate();
  el.form.querySelector('input[name="category"][value="' + state.lastCategory + '"]').checked = true;
  bindEvents();
  render();
})();
