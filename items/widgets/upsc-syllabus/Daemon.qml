import QtQuick
import Quickshell
import "Syllabus.js" as S

// The syllabus and what's done, shared by the widget and the settings.
Scope {
    id: root
    property var plugin

    // { "gs2:4": "done" | "revised" }
    property var marks: plugin?.get("marks", {}) ?? {}
    // your optional subject: { name, topics: [...] }
    property var optional: plugin?.get("optional", { name: "", topics: [] }) ?? { name: "", topics: [] }
    property string stage: plugin?.get("stage", "all") ?? "all"      // all | Prelims | Mains
    property string paper: plugin?.get("paper", "pre1") ?? "pre1"    // the one the widget shows

    readonly property var papers: {
        const l = S.papers.slice()
        if (optional.topics.length)
            l.push({ id: "opt", stage: "Mains", name: optional.name ? "Optional: " + optional.name : "Optional", topics: optional.topics })
        return stage === "all" ? l : l.filter(p => p.stage === stage)
    }
    readonly property var current: papers.find(p => p.id === paper) ?? papers[0] ?? null

    function mark(k) { return marks[k] ?? "" }
    // none → done → revised → none
    function cycle(k) {
        const m = Object.assign({}, marks), now = m[k] ?? ""
        if (now === "") m[k] = "done"
        else if (now === "done") m[k] = "revised"
        else delete m[k]
        marks = m
        plugin.set("marks", m)
    }
    function counts(p) {
        let done = 0, revised = 0
        for (let i = 0; i < p.topics.length; i++) {
            const v = marks[p.id + ":" + i]
            if (v === "done") done++
            else if (v === "revised") { done++; revised++ }
        }
        return { done: done, revised: revised, total: p.topics.length }
    }
    function progress(p) { const c = counts(p); return c.total ? c.done / c.total : 0 }
    readonly property real overall: {
        marks
        let d = 0, t = 0
        for (const p of papers) { const c = counts(p); d += c.done; t += c.total }
        return t ? d / t : 0
    }

    function show(id) { paper = id; plugin.set("paper", id) }
    function setStage(s) { stage = s; plugin.set("stage", s); if (!papers.some(p => p.id === paper)) show(papers[0]?.id ?? "pre1") }
    function clearPaper(id) {
        const m = Object.assign({}, marks)
        for (const k in m) if (k.startsWith(id + ":")) delete m[k]
        marks = m
        plugin.set("marks", m)
    }

    // the optional subject
    function saveOptional(o) { optional = o; plugin.set("optional", o) }
    function setOptionalName(n) { saveOptional({ name: n, topics: optional.topics }) }
    // one topic, or several pasted one per line
    function addOptional(text) {
        const add = text.split("\n").map(x => x.trim()).filter(x => x)
        if (add.length) saveOptional({ name: optional.name, topics: optional.topics.concat(add) })
    }
    // removing a topic moves the ticks of the ones after it along
    function removeOptional(i) {
        const t = optional.topics.slice()
        t.splice(i, 1)
        const m = Object.assign({}, marks)
        for (let j = i; j < optional.topics.length; j++) {
            const next = m["opt:" + (j + 1)]
            if (next) m["opt:" + j] = next
            else delete m["opt:" + j]
        }
        marks = m
        plugin.set("marks", m)
        saveOptional({ name: optional.name, topics: t })
    }
}
