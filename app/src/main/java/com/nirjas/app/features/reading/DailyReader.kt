package com.nirjas.app.features.reading

import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalUriHandler
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.LifecycleEventObserver
import androidx.lifecycle.compose.LocalLifecycleOwner
import com.nirjas.app.data.daily.*
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext

@Composable
private fun useBriefing(reload: Int, render: @Composable (Briefing?, Boolean, Boolean) -> Unit) {
    val context = LocalContext.current
    val store = remember(context) { BriefingStore(context) }
    var edition by remember { mutableStateOf<Briefing?>(null) }
    var busy by remember { mutableStateOf(true) }
    var offline by remember { mutableStateOf(false) }
    var resume by remember { mutableIntStateOf(0) }
    var checked by remember { mutableLongStateOf(0L) }
    val owner = LocalLifecycleOwner.current
    DisposableEffect(owner) {
        val observer = LifecycleEventObserver { _, event ->
            if (event == Lifecycle.Event.ON_RESUME && checked > 0L &&
                System.currentTimeMillis() - checked > 900_000L) resume++
        }
        owner.lifecycle.addObserver(observer)
        onDispose { owner.lifecycle.removeObserver(observer) }
    }
    LaunchedEffect(reload, resume) {
        busy = true
        if (edition == null) edition = withContext(Dispatchers.IO) { store.offline() }
        val latest = withContext(Dispatchers.IO) { runCatching { store.refresh() }.getOrNull() }
        offline = latest == null
        if (latest != null) edition = latest
        checked = System.currentTimeMillis()
        busy = false
    }
    render(edition, busy, offline)
}

@Composable
fun DailyPreview(open: () -> Unit) {
    useBriefing(0) { edition, _, offline ->
        Surface(onClick = open, modifier = Modifier.fillMaxWidth().testTag("daily-open"),
            shape = RoundedCornerShape(20.dp), color = MaterialTheme.colorScheme.primary) {
            Column(Modifier.padding(18.dp), verticalArrangement = Arrangement.spacedBy(9.dp)) {
                Text("দৈনিক সংস্করণ  •  " + (edition?.date?.toString() ?: "Nirjas") +
                    if (offline && edition != null) "  •  অফলাইন" else "", fontSize = 13.sp)
                Text(edition?.stories?.first()?.title?.bn ?: "সর্বশেষ প্রকাশিত সংস্করণ পড়ুন",
                    fontWeight = FontWeight.Bold, fontSize = 21.sp, lineHeight = 30.sp)
                if (edition != null) Text("${edition.stories.size} সংবাদ   ·   ${edition.words.size} শব্দ ও বাক্যাংশ   ·   ${edition.quiz.size} প্রশ্ন", fontSize = 13.sp)
                Text("পড়ুন ও অনুশীলন করুন  →", fontWeight = FontWeight.SemiBold)
            }
        }
    }
}

@Composable
fun DailyReader() {
    var reload by remember { mutableIntStateOf(0) }
    var english by rememberSaveable { mutableStateOf(false) }
    var tab by rememberSaveable { mutableIntStateOf(0) }
    fun label(bn: String, en: String) = if (english) en else bn
    useBriefing(reload) { edition, busy, offline ->
        Column(Modifier.fillMaxSize()) {
            Row(Modifier.fillMaxWidth().padding(horizontal = 16.dp), verticalAlignment = Alignment.CenterVertically) {
                Column(Modifier.weight(1f)) {
                    Text(edition?.date?.toString() ?: "Nirjas", fontWeight = FontWeight.Bold)
                    if (offline) Text(label("অফলাইন", "Offline"), fontSize = 12.sp)
                }
                TextButton(onClick = { english = !english }) { Text(if (english) "বাংলা" else "English") }
                TextButton(onClick = { reload++ }, enabled = !busy) { Text(label("হালনাগাদ", "Refresh")) }
            }
            if (busy) LinearProgressIndicator(Modifier.fillMaxWidth())
            if (edition == null) {
                Text(if (busy) label("সংস্করণ আসছে…", "Loading…") else
                    label("সংস্করণ পাওয়া যায়নি। আবার চেষ্টা করুন।", "No saved edition. Please retry."),
                    Modifier.padding(20.dp))
                return@Column
            }
            TabRow(selectedTabIndex = tab) {
                listOf(label("সংবাদ", "News"), label("শব্দ", "Words"), label("অনুশীলন", "Quiz"))
                    .forEachIndexed { index, title ->
                        Tab(selected = tab == index, onClick = { tab = index },
                            modifier = Modifier.testTag("daily-tab-" + index), text = { Text(title) })
                    }
            }
            key(edition.digest) {
                var answers by rememberSaveable { mutableStateOf(IntArray(edition.quiz.size) { -1 }) }
                if (tab == 2) {
                    Row(Modifier.fillMaxWidth().padding(horizontal = 16.dp), verticalAlignment = Alignment.CenterVertically) {
                        val score = answers.indices.count { answers[it] == edition.quiz[it].correct }
                        val done = answers.count { it >= 0 }
                        Text(label("সঠিক $score / $done", "Correct $score / $done"), Modifier.weight(1f))
                        TextButton(onClick = { answers = IntArray(edition.quiz.size) { -1 } }) {
                            Text(label("আবার শুরু", "Restart"))
                        }
                    }
                }
                key(tab) {
                    LazyColumn(Modifier.fillMaxSize(), contentPadding = PaddingValues(14.dp),
                        verticalArrangement = Arrangement.spacedBy(12.dp)) {
                        when (tab) {
                            0 -> itemsIndexed(edition.stories) { index, item ->
                                StoryCard(index, item, english)
                            }
                            1 -> itemsIndexed(edition.words) { _, term ->
                                DailyPanel {
                                    Text(term.group, color = MaterialTheme.colorScheme.primary, fontSize = 12.sp)
                                    Text(term.word, fontSize = 20.sp, fontWeight = FontWeight.Bold)
                                    Text(term.meaning.show(english), fontWeight = FontWeight.Medium)
                                    Text(term.meaning.show(!english), fontSize = 14.sp)
                                    HorizontalDivider()
                                    Text(term.example, lineHeight = 23.sp)
                                }
                            }
                            else -> itemsIndexed(edition.quiz) { index, question ->
                                val answer = answers[index]
                                DailyPanel {
                                    Text("${index + 1} / ${edition.quiz.size}", color = MaterialTheme.colorScheme.primary)
                                    Text(question.prompt.show(english), fontWeight = FontWeight.SemiBold, lineHeight = 25.sp)
                                    question.options.forEachIndexed { n, opt ->
                                        val prefix = when {
                                            answer == -1 -> ""
                                            n == question.correct -> "✓  "
                                            n == answer -> "✕  "
                                            else -> ""
                                        }
                                        OutlinedButton(
                                            onClick = {
                                                if (answers[index] < 0) answers = answers.copyOf().also { it[index] = n }
                                            }, modifier = Modifier.fillMaxWidth().testTag("daily-option-$index-$n"),
                                            shape = RoundedCornerShape(10.dp)
                                        ) { Text(prefix + opt.show(english), Modifier.fillMaxWidth()) }
                                    }
                                    if (answer >= 0) {
                                        Text(if (answer == question.correct) label("সঠিক", "Correct")
                                            else label("সঠিক উত্তর", "Answer") + " · " + question.options[question.correct].show(english),
                                            fontWeight = FontWeight.Bold, modifier = Modifier.testTag("daily-answer-$index"))
                                        Text(question.explanation.show(english), lineHeight = 24.sp)
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}

@Composable
private fun DailyPanel(content: @Composable ColumnScope.() -> Unit) {
    Surface(shape = RoundedCornerShape(16.dp), color = MaterialTheme.colorScheme.surface,
        modifier = Modifier.fillMaxWidth()) {
        Column(Modifier.padding(16.dp), verticalArrangement = Arrangement.spacedBy(10.dp), content = content)
    }
}

@Composable
private fun StoryCard(index: Int, report: Report, en: Boolean) {
    var expanded by rememberSaveable { mutableStateOf(false) }
    val handler = LocalUriHandler.current
    var failed by remember { mutableStateOf(false) }
    DailyPanel {
        Text((index + 1).toString().padStart(2, '0'), color = MaterialTheme.colorScheme.primary)
        Text(report.title.show(en), fontSize = 20.sp, lineHeight = 29.sp, fontWeight = FontWeight.Bold)
        Text(report.brief.show(en), lineHeight = 26.sp)
        val label = when (report.check) {
            "overlap" -> if (en) "Similar reporting found" else "অন্য প্রতিবেদনেও মিল আছে"
            "conflict" -> if (en) "Reports differ · check sources" else "অমিল আছে · উৎস যাচাই করুন"
            "single" -> if (en) "Single source" else "একটি সূত্র"
            else -> if (en) "Not independently confirmed" else "স্বতন্ত্রভাবে নিশ্চিত নয়"
        }
        Text(label, color = if (report.check == "conflict") MaterialTheme.colorScheme.error
            else MaterialTheme.colorScheme.primary, fontSize = 13.sp)
        TextButton(onClick = { expanded = !expanded }) {
            Text(if (expanded) (if (en) "Close" else "বন্ধ করুন")
                else if (en) "Details and sources" else "বিস্তারিত ও সূত্র")
        }
        if (expanded) {
            if (report.brief != report.detail) Text(report.detail.show(en), lineHeight = 26.sp)
            (report.sources + report.comparisons).distinctBy { it.url }.forEach { link ->
                TextButton(onClick = { failed = runCatching { handler.openUri(link.url) }.isFailure }) {
                    Text(link.name + "  ↗")
                }
            }
            if (failed) Text(if (en) "Cannot open browser" else "ব্রাউজার খোলা যায়নি")
        }
    }
}
