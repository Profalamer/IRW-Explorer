'use strict';

const bundled = require('./catalog-index.json');
const bundledRelease = require('./catalog-release.json').release;

let catalog = bundled;
let activeRelease = bundledRelease;
let topics, formats, initials, languages;
const pageSize = 50;
function tableInitial(table) {
    const first = table.charAt(0).toUpperCase();
    return /^[A-Z]$/.test(first) ? first : '#';
}
function facets() {
    topics = distinct(catalog, 'topic', true);
    formats = distinct(catalog, 'format');
    initials = [...new Set(catalog.map(row => tableInitial(row.table)))].sort();
    const languageNames = new Intl.DisplayNames(['en'], { type: 'language' });
    const explicitLanguageNames = { tet: 'Tetum' };
    languages = distinct(catalog, 'language', true)
        .map(code => {
            const name = explicitLanguageNames[code] || languageNames.of(code);
            if (!name || name === code)
                return null;
            return { name: code, title: name.charAt(0).toLocaleUpperCase('en') + name.slice(1) };
        })
        .filter(Boolean)
        .sort((a, b) => a.title.localeCompare(b.title));
    
}
facets();

function setupUpdates(ui) {
    const host = ui.updates.el;
    if (host.syncCatalog) return host.syncCatalog();
    const doc = host.ownerDocument;
    const options = ui.view.model.options;
    const button = doc.createElement('button');
    button.type='button';
    button.className='jmv-action-button';
    button.style.cssText='display:block;box-sizing:border-box;width:250px;max-width:100%;margin:0;text-align:center';
    button.textContent='Check and update IRW catalog';
    const status=doc.createElement('span');
    status.style.cssText='display:block;margin:8px 0 0;padding:0;text-align:left;white-space:normal';
    status.setAttribute('role','status');
    const reset=doc.createElement('button');
    reset.type='button';
    reset.textContent='Use bundled v'+bundledRelease;
    reset.style.margin='6px 0 0';
    host.append(button,status,reset);
    const read=()=>options.getOption('catalogState').getValue() || 'bundled';
    let last, pending, batches=[], previous=bundledRelease, deadline;
    const request=value=>options.setOptionValue('catalogState',value);
    function switchCatalog(rows, version) {
        catalog=rows;
        activeRelease=version;
        facets();
        if (ui.tableId.value() && !catalog.some(row=>row.table===ui.tableId.value())) ui.tableId.setValue('');
        load(ui);
    }
    function getPage(version, offset) {
        pending=setTimeout(()=>send('page:'+previous+':'+version+':'+offset+':'+Date.now()),0);
    }
    function send(state) {
        clearTimeout(deadline);
        request(state);
        host.syncCatalog();
        deadline=setTimeout(()=>{
            if (read()!==state) return;
            batches=[];
            request(activeRelease+'\nCatalog check timed out. Try again.');
            host.syncCatalog();
        },120000);
    }
    host.syncCatalog=(reply)=>{
        const state=reply || read();
        if (last===state) return;
        last=state;
        if (/^(check|page):/.test(state)) {
            status.textContent='Checking IRW… The first update may take up to a minute.';
            button.disabled=true;
            reset.hidden=false;
            return;
        }
        const [release,message,meta,...lines]=state.split('\n');
        const version=release==='bundled' ? bundledRelease : Number(release);
        if (meta?.startsWith('batch:')) {
            const [,start,end,total]=meta.split(':').map(Number);
            if (start===0) batches=[];
            if (start!==batches.length) {
                batches=[];
                getPage(version,0);
                return;
            }
            for (const line of lines) {
                const [table,title,construct,topic,language,format,design,n,authors,descriptionLabel,long,download,wording]=line.split('\t');
                batches.push({table,title,construct,topic,language,format,authors,descriptionLabel,
                    longitudinal:design ? design==='TRUE' : null,n_participants:n?Number(n):null,
                    response_layout_required:long==='TRUE',downloadable:download==='TRUE',hasText:wording==='TRUE'});
            }
            status.textContent='Loading IRW v'+version+' ('+end.toLocaleString()+' of '+total.toLocaleString()+' tables)…';
            button.disabled=true;
            reset.hidden=false;
            if (end<total) { getPage(version,end); return; }
            const ready=batches;
            batches=[];
            pending=setTimeout(()=>{
                options.beginEdit();
                try {
                    switchCatalog(ready,version);
                    request(version+'\n'+message);
                } finally {
                    options.endEdit();
                }
                host.syncCatalog();
            },0);
        } else if (version!==activeRelease) {
            if (version===bundledRelease) switchCatalog(bundled,bundledRelease);
            else if (!message?.startsWith('Check failed')) {
                getPage(version,0);
                return;
            }
        }
        status.textContent=message || 'IRW v'+version;
        button.disabled=false;
        reset.hidden=version===bundledRelease;
    };
    button.addEventListener('click',()=>{
        previous=activeRelease;
        batches=[];
        send('check:'+previous+':'+Date.now());
    });
    reset.addEventListener('click',()=>{
        clearTimeout(pending);
        clearTimeout(deadline);
        previous=bundledRelease;
        batches=[];
        request('bundled');
        host.syncCatalog();
    });
    const win=doc.defaultView;
    function receive(event) {
        if (!host.isConnected || !event.source || event.source===win ||
            event.source.parent!==win.parent) return;
        if (event.origin==='null' || new URL(event.origin).hostname!==win.location.hostname) return;
        const data=event.data;
        if (data?.type!=='irw-catalog-result' || data.request!==read() ||
            !/^(check|page):/.test(data.request) || typeof data.answer!=='string') return;
        clearTimeout(deadline);
        host.syncCatalog(data.answer);
        if (!data.answer.includes('\nbatch:')) request(data.answer);
    }
    win.addEventListener('message',receive);
    const cleanup=setInterval(()=>{
        if (host.isConnected) return;
        win.removeEventListener('message',receive);
        clearTimeout(pending);
        clearTimeout(deadline);
        clearInterval(cleanup);
    },1000);
    host.syncCatalog();
}

function distinct(rows, field, split = false) {
    const values = rows.flatMap(row => split ? row[field].split(', ') : [row[field]]);
    return [...new Set(values.filter(Boolean))].sort();
}

// jamovi's native ComboBox uses HTML option labels.
function escapeLabel(label) {
    return label.replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;');
}

function setChoices(control, choices) {
    const next = choices.map(({ name, title }) => ({ name, title: escapeLabel(title) }));
    const current = control.getPropertyValue('options') || [];
    if (next.length !== current.length ||
        next.some((option, i) => option.name !== current[i].name || option.title !== current[i].title))
        control.setPropertyValue('options', next);
}

function facet(control, label, values) {
    const choices = values.map(value => typeof value === 'string' ? { name: value, title: value } : value);
    setChoices(control, [{ name: '', title: label }, ...choices]);
}

function updateSelections(ui) {
    const topic = ui.topic.value();
    const minimum = Number((ui.sample.value() || '').slice(1)) || 0;
    const design = ui.design.value();
    const language = ui.language.value();
    const format = ui.format.value();
    const initial = ui.initial.value();
    const titleQuery = (ui.titleQuery.value() || "").trim().toLowerCase();
    const authorQuery = (ui.authorQuery.value() || "").trim().toLowerCase();
    const constructQuery = (ui.constructQuery.value() || "").trim().toLowerCase();
    const tableQuery = (ui.tableQuery.value() || "").trim().toLowerCase();
    const matched = catalog.filter(row =>
        (!minimum || (row.n_participants !== null && row.n_participants >= minimum)) &&
        (!design || design === 'any' || row.longitudinal === (design === 'longitudinal')) &&
        (!topic || row.topic.split(', ').includes(topic)) &&
        (!language || row.language.split(', ').includes(language)) &&
        (!format || row.format === format) &&
        (!initial || tableInitial(row.table) === initial) &&
        (!titleQuery || row.title.toLowerCase().includes(titleQuery)) &&
        (!authorQuery || row.authors.toLowerCase().includes(authorQuery)) &&
        (!constructQuery || row.construct.toLowerCase().includes(constructQuery)) &&
        (!tableQuery || row.table.toLowerCase().includes(tableQuery)));

    const pageCount = Math.max(1, Math.ceil(matched.length / pageSize));
    const page = Math.min(Math.max(1, Number(ui.page.value()) || 1), pageCount);
    const range = Array.from({ length: pageCount }, (_, i) => {
        const start = i * pageSize;
        return { name: String(i + 1), title: matched.length
            ? `${start + 1}–${Math.min(start + pageSize, matched.length)} of ${matched.length}`
            : 'No matching datasets' };
    });
    setChoices(ui.page, range);
    if (ui.page.value() !== String(page))
        ui.page.setValue(String(page));

    const onPage = matched.slice((page - 1) * pageSize, page * pageSize);
    const selected = catalog.find(row => row.table === ui.tableId.value());
    if (selected && ((initial && tableInitial(selected.table) !== initial) ||
        (titleQuery && !selected.title.toLowerCase().includes(titleQuery)) ||
        (authorQuery && !selected.authors.toLowerCase().includes(authorQuery)) ||
        (constructQuery && !selected.construct.toLowerCase().includes(constructQuery)) ||
        (tableQuery && !selected.table.toLowerCase().includes(tableQuery)))) {
        ui.tableId.setValue('');
        return;
    }
    if (selected && !onPage.includes(selected))
        onPage.unshift(selected);
    const datasets = onPage.map(row => ({
        name: row.table,
        title: row.title === row.table ? (row.descriptionLabel ? `${row.table} · ${row.descriptionLabel}` : row.table) : `${row.table} · ${row.title.slice(0, 60)}`
    }));
    setChoices(ui.tableId, [{ name: '', title: datasets.length ? 'Select a dataset' : 'No matching datasets' }, ...datasets]);
    const canImport = Boolean(selected?.downloadable);
    ui.showText.setEnabled(Boolean(selected?.hasText));
    ui.validate.setEnabled(canImport);
    ui.open.setEnabled(canImport);
}

function load(ui) {
    setupUpdates(ui);
    setChoices(ui.layout, [
        { name: 'wide', title: 'One row per participant' },
        { name: 'long', title: 'One row per response' }
    ]);
    if (ui.layout.value() === 'auto')
        ui.layout.setValue('wide');
    facet(ui.topic, 'Any topic', topics);
    facet(ui.language, 'Any language', languages);
    const saved = ui.language.value();
    const aliases = { ar: 'ara', deu: 'ger', fra: 'fre', zho: 'chi', ff: 'ful' };
    const restored = Object.hasOwn(aliases, saved) ? aliases[saved] : saved;
    if (saved && (restored !== saved || !languages.some(language => language.name === restored)))
        ui.language.setValue(languages.some(language => language.name === restored) ? restored : '');
    facet(ui.format, 'Any response format', formats);
    facet(ui.initial, 'Any letter', initials.map(letter => ({
        name: letter, title: letter === '#' ? 'Numbers and other characters' : letter
    })));
    updateSelections(ui);
}

function filterChanged(ui) {
    if (ui.page.value() !== '1')
        ui.page.setValue('1');
    updateSelections(ui);
}

module.exports = {
    view_loaded: load,
    view_updated: load,
    topic_changed: filterChanged,
    sample_changed: filterChanged,
    design_changed: filterChanged,
    language_changed: filterChanged,
    format_changed: filterChanged,
    initial_changed: filterChanged,
    titleQuery_changed: filterChanged,
    authorQuery_changed: filterChanged,
    constructQuery_changed: filterChanged,
    tableQuery_changed: filterChanged,
    page_changed: updateSelections,
    tableId_changed(ui) {
        const options = ui.view.model.options;
        options.beginEdit();
        try {
            const selected = catalog.find(row => row.table === ui.tableId.value());
            const wasAutomatic = options.getOption('layoutAutoSelected').getValue();
            if (selected?.response_layout_required && ui.layout.value() === 'wide') {
                ui.layout.setValue('long');
                options.setOptionValue('layoutAutoSelected', true);
            } else if (!selected?.response_layout_required && wasAutomatic) {
                options.setOptionValue('layoutAutoSelected', false);
                ui.layout.setValue('wide');
            }
            options.setOptionValue('waveRow', -1);
            options.setOptionValue('wave', '');
            updateSelections(ui);
        } finally {
            options.endEdit();
        }
    }
};
