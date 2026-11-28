package com.love.violetmemories;

import android.app.Activity;
import android.app.Dialog;
import android.content.ContentResolver;
import android.content.ContentValues;
import android.content.Intent;
import android.content.SharedPreferences;
import android.graphics.Canvas;
import android.graphics.Color;
import android.graphics.Paint;
import android.graphics.PathEffect;
import android.graphics.PorterDuff;
import android.graphics.PorterDuffXfermode;
import android.graphics.RectF;
import android.graphics.drawable.Drawable;
import android.net.Uri;
import android.os.Build;
import android.os.Bundle;
import android.provider.MediaStore;
import android.text.Editable;
import android.text.InputType;
import android.text.TextUtils;
import android.text.TextWatcher;
import android.util.TypedValue;
import android.view.Gravity;
import android.view.View;
import android.view.ViewGroup;
import android.view.Window;
import android.view.WindowManager;
import android.view.animation.DecelerateInterpolator;
import android.widget.EditText;
import android.widget.FrameLayout;
import android.widget.ImageView;
import android.widget.LinearLayout;
import android.widget.ScrollView;
import android.widget.TextView;
import android.widget.Toast;

import org.json.JSONArray;
import org.json.JSONObject;

import java.io.ByteArrayOutputStream;
import java.io.InputStream;
import java.io.OutputStream;
import java.nio.charset.StandardCharsets;
import java.text.ParseException;
import java.text.SimpleDateFormat;
import java.util.ArrayList;
import java.util.Collections;
import java.util.Comparator;
import java.util.Date;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;

public class MainActivity extends Activity {
    private static final String PREFS = "violet_memories";
    private static final String KEY = "records_json_v1";
    private static final int REQ_IMPORT = 1001;
    private static final int SCREEN_HOME = 0, SCREEN_DETAIL = 1, SCREEN_ADD = 2;
    private static final int BG = Color.parseColor("#F6F1F8");
    private static final int SURFACE = Color.WHITE;
    private static final int TEXT = Color.parseColor("#34284D");
    private static final int MUTED = Color.parseColor("#6F6481");
    private static final int ACCENT = Color.parseColor("#7C5AA6");
    private static final int ACCENT_DARK = Color.parseColor("#5F4188");
    private static final int BLUE = Color.parseColor("#6FA8DC");
    private static final int BLUE_DARK = Color.parseColor("#3D85C6");
    private static final int RED = Color.parseColor("#D96A7B");
    private static final int RED_DARK = Color.parseColor("#C43F57");
    private final List<Record> records = new ArrayList<>();
    private SharedPreferences prefs;
    private FrameLayout host;
    private ScrollView homeScroll;
    private int homeScrollY;
    private int currentScreen = SCREEN_HOME;
    private int currentId = -1;
    private TextView detailTitle, detailQuote, detailDesc, detailDaysLabel, detailDaysValue, detailAnniversaryValue;
    private Dialog editDialog, deleteDialog;

    @Override protected void onCreate(Bundle b) {
        super.onCreate(b);
        prefs = getSharedPreferences(PREFS, MODE_PRIVATE);
        loadRecords();
        host = new FrameLayout(this);
        host.setBackgroundColor(BG);
        setContentView(host);
        if (records.isEmpty()) {
            records.addAll(defaultRecords());
            saveRecords();
        }
        showHome(false);
        registerPredictiveBack();
    }

    @Override public void onBackPressed() { handleBack(); }

    private void registerPredictiveBack() {
        if (Build.VERSION.SDK_INT >= 33) {
            getOnBackInvokedDispatcher().registerOnBackInvokedCallback(
                    android.window.OnBackInvokedDispatcher.PRIORITY_DEFAULT, this::handleBack);
        }
    }

    private void handleBack() {
        if (editDialog != null && editDialog.isShowing()) { closeEditDialog(null); return; }
        if (deleteDialog != null && deleteDialog.isShowing()) { deleteDialog.dismiss(); deleteDialog = null; return; }
        if (currentScreen == SCREEN_DETAIL || currentScreen == SCREEN_ADD) { showHome(true); return; }
        finish();
    }

    private void loadRecords() {
        records.clear();
        String raw = prefs.getString(KEY, "");
        if (TextUtils.isEmpty(raw)) return;
        try {
            JSONArray arr = new JSONArray(raw);
            for (int i = 0; i < arr.length(); i++) records.add(Record.from(arr.getJSONObject(i)));
        } catch (Exception e) { records.clear(); }
    }

    private void saveRecords() {
        JSONArray arr = new JSONArray();
        for (Record r : records) arr.put(r.toJson());
        prefs.edit().putString(KEY, arr.toString()).apply();
    }

    private List<Record> defaultRecords() {
        List<Record> list = new ArrayList<>();
        list.add(new Record(101, "2023.03.27", "相恋之始", "在内乡高中的校园里，我们正式确定了情侣关系。一切美好的起点。", 0, true));
        list.add(new Record(102, "2023.04.01", "初次约会", "第一次去内乡县衙约会。我们一起看了《铃芽之旅》，并许下了下一个三年之约，留下了青涩又美好的回忆。", 0, true));
        list.add(new Record(103, "2023.06.13", "一吻定情", "在内乡县衙旁的“莱雅客”汉堡店，青涩悸动的初吻印记，定格了我们的心动。", 0, true));
        list.add(new Record(104, "2025.05.03", "毕业日 · 青涩初探", "五一劳动节的武汉之旅，在城市便捷酒店。打破界限的初次尝试，虽然浅尝辄止，却是最珍贵的蜕变。", 0, true));
        list.add(new Record(105, "2025.05.04", "结合日 · 初试云雨", "依然在武汉的城市便捷酒店。第一次完全交合，将彼此毫无保留地交给了对方。", 2, true));
        list.add(new Record(106, "2025.07.05", "盛夏热恋", "暑假回到家乡，在内乡的私人影院里，再次感受彼此的温度。", 2, false));
        list.add(new Record(107, "2025.08.10", "夏末白昼", "依旧是内乡的私人影院，日光下的温柔缱绻。", 2, false));
        list.add(new Record(108, "2025.09.04", "秋日呢喃", "暑假的尾声，私人影院里的相拥与不舍。", 2, false));
        list.add(new Record(109, "2025.10.01", "金秋欢愉", "开学后的国庆长假回到家乡，熟悉的私人影院，久别重逢的喜悦。", 2, false));
        list.add(new Record(110, "2025.10.06", "假日余韵", "国庆假期的尾声，私人影院里的依依不舍。", 2, false));
        list.add(new Record(111, "2025.12.19", "跨城奔赴", "难掩冬日的思念，乘坐高铁从郑州奔赴荆州。在秋果酒店久违的温存。", 2, false));
        list.add(new Record(112, "2025.12.20", "拥你入怀", "荆州秋果酒店，冬日里最温暖的拥抱。", 2, false));
        list.add(new Record(113, "2026.01.27", "新年伊始 · 小插曲", "寒假回家。因为措施没弄好险些怀孕，是一次深刻又后怕的记忆。", 1, false));
        list.add(new Record(114, "2026.02.26", "破镜重圆", "和好如初后，在私人影院里失而复得的喜悦。", 1, false));
        list.add(new Record(115, "2026.04.03", "春日赴约", "清明假期再次从郑州奔赴荆州相聚。秋果酒店里春日之夜的浪漫。", 1, false));
        list.add(new Record(116, "2026.04.04", "朝夕相伴", "荆州秋果酒店。早上 7:00 与下午 3:00，一整天的腻歪与陪伴。", 2, false));
        list.add(new Record(117, "2026.04.06", "清晨美好", "荆州秋果酒店。早上 7:30 的晨曦中，带着临别的贪恋。", 1, false));
        return list;
    }

    private Record find(int id) {
        for (Record r : records) if (r.id == id) return r;
        return null;
    }

    private void showHome(boolean animated) {
        currentScreen = SCREEN_HOME;
        currentId = -1;
        ScrollView scroll = buildHome();
        setScreen(scroll, animated);
        scroll.post(() -> scroll.scrollTo(0, Math.max(0, homeScrollY)));
    }

    private void showDetail(int id) {
        Record r = find(id);
        if (r == null) return;
        currentId = id;
        homeScrollY = homeScroll != null ? homeScroll.getScrollY() : homeScrollY;
        currentScreen = SCREEN_DETAIL;
        setScreen(buildDetail(r), true);
    }

    private void showAdd() {
        currentScreen = SCREEN_ADD;
        homeScrollY = homeScroll != null ? homeScroll.getScrollY() : homeScrollY;
        setScreen(buildForm(null), true);
    }

    private void setScreen(View next, boolean animated) {
        host.removeAllViews();
        host.addView(next, new FrameLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT));
        if (animated) {
            next.setAlpha(0f);
            next.setTranslationX(36f * getResources().getDisplayMetrics().density);
            next.animate().alpha(1f).translationX(0f).setDuration(220).setInterpolator(new DecelerateInterpolator(1.5f)).start();
        }
    }
    private ScrollView buildHome() {
        ScrollView scroll = new ScrollView(this);
        scroll.setBackgroundColor(BG);
        scroll.setOverScrollMode(View.OVER_SCROLL_NEVER);
        homeScroll = scroll;

        LinearLayout root = column();
        root.setPadding(0, 0, 0, dp(30));
        scroll.addView(root, matchWrap());
        root.addView(header(), matchWrap());

        Collections.sort(records, (a, b) -> a.date.compareTo(b.date));
        for (Record r : records) {
            LinearLayout.LayoutParams lp = matchWrap();
            lp.leftMargin = dp(24);
            lp.rightMargin = dp(24);
            lp.topMargin = dp(20);
            root.addView(homeCard(r), lp);
        }

        LinearLayout.LayoutParams addLp = matchWrap();
        addLp.leftMargin = dp(24);
        addLp.rightMargin = dp(24);
        addLp.topMargin = dp(20);
        root.addView(addCard(), addLp);

        LinearLayout.LayoutParams footerLp = matchWrap();
        footerLp.leftMargin = dp(24);
        footerLp.rightMargin = dp(24);
        footerLp.topMargin = dp(30);
        root.addView(footer(), footerLp);
        return scroll;
    }

    private View header() {
        LinearLayout wrap = column();
        wrap.setGravity(Gravity.CENTER_HORIZONTAL);
        wrap.setPadding(dp(24), dp(56), dp(24), dp(40));
        wrap.setBackground(round(Color.argb(178, 255, 255, 255), dp(36)));

        TextView t = text("Our Violet Memories", 32, ACCENT, true);
        t.setGravity(Gravity.CENTER_HORIZONTAL);
        TextView s = text("从内乡高中的青涩到跨越双城的奔赶\n记录属于我们的每一次心动与缠绵", 14, MUTED, false);
        s.setGravity(Gravity.CENTER_HORIZONTAL);
        s.setLineSpacing(dp(4), 1.0f);
        s.setPadding(0, dp(12), 0, 0);

        TextView total = text("交合总计：" + totalCount() + " 次", 14, Color.WHITE, true);
        total.setGravity(Gravity.CENTER);
        total.setPadding(dp(24), dp(10), dp(24), dp(10));
        total.setBackground(round(ACCENT, dp(100)));

        LinearLayout.LayoutParams totalLp = wrap();
        totalLp.topMargin = dp(24);
        wrap.addView(t, matchWrap());
        wrap.addView(s, matchWrap());
        wrap.addView(total, totalLp);
        return wrap;
    }



    private View statBox(String a, String b) {
        LinearLayout box = column();
        box.setPadding(dp(16), dp(14), dp(16), dp(14));
        box.setBackground(cardSurface(true));
        TextView v = text(a, 24, ACCENT_DARK, true);
        TextView l = text(b, 12, MUTED, false);
        l.setPadding(0, dp(4), 0, 0);
        box.addView(v, matchWrap());
        box.addView(l, matchWrap());
        return box;
    }

    private View homeCard(Record r) {
        boolean special = r.special || r.count == 0;
        LinearLayout card = column();
        card.setPadding(dp(24), dp(24), dp(24), dp(24));
        card.setBackground(special ? round(Color.parseColor("#D6C4E0"), dp(20)) : cardSurface(false));

        LinearLayout cardHeader = row();
        cardHeader.setGravity(Gravity.CENTER_VERTICAL);
        TextView date = text(r.date, 14, special ? Color.parseColor("#4A3363") : MUTED, true);
        TextView badge = pill(r.count > 0 ? r.count + " 次" : "纪念", special ? Color.WHITE : Color.parseColor("#B49BC2"), special ? ACCENT : Color.WHITE);
        cardHeader.addView(date, weight(1));
        cardHeader.addView(badge, wrap());

        TextView title = text(r.title, 20, special ? Color.parseColor("#4A3363") : ACCENT, true);
        title.setPadding(0, dp(12), 0, 0);

        card.addView(cardHeader, matchWrap());
        card.addView(title, matchWrap());
        card.setOnClickListener(v -> showDetail(r.id));
        return card;
    }


    private View addCard() {
        LinearLayout card = row();
        card.setGravity(Gravity.CENTER);
        card.setMinimumHeight(dp(110));
        card.setPadding(dp(24), dp(24), dp(24), dp(24));
        card.setBackground(dashedRound(Color.parseColor("#B49BC2"), Color.argb(105, 255, 255, 255), dp(20), dp(2), dp(10), dp(6)));

        TextView plus = text("+", 32, ACCENT, false);
        TextView label = text("续写新篇章", 16, ACCENT, true);
        label.setPadding(dp(10), 0, 0, 0);
        card.addView(plus, wrap());
        card.addView(label, wrap());
        card.setOnClickListener(v -> showAdd());
        return card;
    }



    private View footer() {
        LinearLayout footer = column();
        footer.setGravity(Gravity.CENTER_HORIZONTAL);

        TextView t = text("时光在走，我们的故事仍在执笔。\n春风秋雨，未完待续...", 12, MUTED, false);
        t.setGravity(Gravity.CENTER_HORIZONTAL);
        t.setLineSpacing(dp(4), 1.0f);
        footer.addView(t, matchWrap());

        LinearLayout actions = row();
        actions.setPadding(0, dp(18), 0, 0);
        actions.addView(backupButton("导出记忆", android.R.drawable.stat_sys_upload_done, ACCENT, false, false, v -> exportData()), weight(1));
        actions.addView(space(dp(12), 0));
        actions.addView(backupButton("导入记忆", android.R.drawable.stat_sys_download_done, ACCENT_DARK, false, false, v -> chooseImport()), weight(1));
        footer.addView(actions, matchWrap());
        return footer;
    }



    private View buildDetail(Record r) {
        ScrollView scroll = new ScrollView(this);
        scroll.setBackgroundColor(BG);
        LinearLayout root = column();
        root.setPadding(dp(18), dp(18), dp(18), dp(28));
        scroll.addView(root, matchWrap());

        LinearLayout top = row();
        top.setGravity(Gravity.CENTER_VERTICAL);
        TextView back = iconButton("返回", android.R.drawable.ic_menu_revert, ACCENT_DARK, false);
        back.setOnClickListener(v -> showHome(true));
        top.addView(back, wrap());
        root.addView(top, matchWrap());

        TextView q = text("“" + quotes[r.id % quotes.length] + "”", 14, MUTED, false);
        q.setPadding(0, dp(22), 0, 0);
        root.addView(q, matchWrap());

        detailTitle = text(r.title, 26, TEXT, true);
        detailTitle.setPadding(0, dp(12), 0, 0);
        root.addView(detailTitle, matchWrap());

        TextView detailDate = text(r.date, 14, MUTED, true);
        detailDate.setPadding(0, dp(10), 0, 0);
        root.addView(detailDate, matchWrap());

        LinearLayout stats = row();
        stats.setPadding(0, dp(18), 0, dp(8));
        stats.addView(statCell(detailDaysValue = text(String.valueOf(Math.abs(daysFrom(r.date)[0])), 26, ACCENT_DARK, true), "天"), weight(1));
        stats.addView(space(dp(12), 0));
        stats.addView(statCell(detailAnniversaryValue = text(String.valueOf(daysFrom(r.date)[1]), 26, BLUE_DARK, true), "周年"), weight(1));
        root.addView(stats, matchWrap());

        detailDaysLabel = text(daysFrom(r.date)[0] < 0 ? "距赴约还有" : daysFrom(r.date)[0] == 0 ? "就是今天" : "已过去", 13, MUTED, false);
        detailDaysLabel.setPadding(0, dp(4), 0, 0);
        root.addView(detailDaysLabel, matchWrap());

        detailDesc = text(r.details, 15, TEXT, false);
        detailDesc.setLineSpacing(dp(6), 1.1f);
        detailDesc.setPadding(0, dp(18), 0, 0);
        root.addView(detailDesc, matchWrap());

        LinearLayout actionRow = row();
        actionRow.setPadding(0, dp(26), 0, 0);
        View edit = actionButton("修改", new PencilDrawable(BLUE_DARK), BLUE, BLUE_DARK, false, v -> showEditDialog(find(r.id)));
        View del = actionButton("删除", new TrashDrawable(RED_DARK), RED, RED_DARK, true, v -> showDeleteDialog(find(r.id)));
        actionRow.addView(edit, weight(1));
        actionRow.addView(space(dp(12), 0));
        actionRow.addView(del, weight(1));
        root.addView(actionRow, matchWrap());
        return scroll;
    }


    private View buildForm(Record item) {
        boolean editing = item != null;
        ScrollView scroll = new ScrollView(this);
        scroll.setBackgroundColor(BG);
        LinearLayout root = column();
        root.setPadding(dp(18), dp(18), dp(18), dp(28));
        scroll.addView(root, matchWrap());

        root.addView(nav(editing ? "修改记忆" : "新增回忆", () -> showHome(true)), matchWrap());

        EditText date = input("日期", "例如 2026.05.20", InputType.TYPE_CLASS_TEXT);
        EditText title = input("标题", "给这一天起个名字", InputType.TYPE_CLASS_TEXT);
        EditText count = input("相拥次数", "1", InputType.TYPE_CLASS_NUMBER);
        EditText details = input("内容", "写下这段回忆", InputType.TYPE_CLASS_TEXT | InputType.TYPE_TEXT_FLAG_MULTI_LINE);
        details.setMinLines(6);
        details.setGravity(Gravity.TOP | Gravity.START);

        if (editing) {
            date.setText(item.date);
            title.setText(item.title);
            count.setText(String.valueOf(item.count));
            details.setText(item.details);
        }

        root.addView(group("日期", date), top(dp(16)));
        root.addView(group("标题", title), top(dp(16)));
        root.addView(group("相拥次数（没有就填 0）", count), top(dp(16)));
        root.addView(group("内容", details), top(dp(16)));

        TextView save = submitButton(editing ? "保存修改" : "保存记忆", BLUE, BLUE_DARK);
        save.setOnClickListener(v -> {
            String d = date.getText().toString().trim();
            String t = title.getText().toString().trim();
            String cText = count.getText().toString().trim();
            String de = details.getText().toString().trim();
            if (d.isEmpty() || t.isEmpty() || de.isEmpty()) { toast("日期、标题、内容都要填写"); return; }
            int c = 0;
            try { c = TextUtils.isEmpty(cText) ? 0 : Integer.parseInt(cText); } catch (Exception ignored) {}
            if (editing) {
                item.date = d; item.title = t; item.count = c; item.details = de; item.special = c == 0; saveRecords(); showDetail(item.id);
            } else {
                int id = nextId();
                records.add(new Record(id, d, t, de, c, c == 0));
                saveRecords();
                showDetail(id);
            }
        });
        root.addView(save, top(dp(22)));
        return scroll;
    }

    private void showEditDialog(Record item) {
        if (item == null) return;
        dismissDialogs();
        Dialog dialog = centerDialog();
        FrameLayout overlay = overlay();
        LinearLayout card = dialogCard(BLUE, Color.parseColor("#EEF6FD"), BLUE_DARK, false);
        card.setPadding(dp(18), dp(18), dp(18), dp(18));
        ScrollView scroll = new ScrollView(this);
        LinearLayout body = column();
        body.setPadding(0, 0, 0, 0);
        scroll.addView(body, matchWrap());

        body.addView(text("修改记忆", 20, BLUE_DARK, true), matchWrap());
        EditText date = input("日期", "例如 2026.05.20", InputType.TYPE_CLASS_TEXT); date.setText(item.date);
        EditText title = input("标题", "给这一天起个名字", InputType.TYPE_CLASS_TEXT); title.setText(item.title);
        EditText count = input("相拥次数", "1", InputType.TYPE_CLASS_NUMBER); count.setText(String.valueOf(item.count));
        EditText details = input("内容", "写下这段回忆", InputType.TYPE_CLASS_TEXT | InputType.TYPE_TEXT_FLAG_MULTI_LINE); details.setText(item.details); details.setMinLines(5); details.setGravity(Gravity.TOP | Gravity.START);
        body.addView(group("日期", date), top(dp(14)));
        body.addView(group("标题", title), top(dp(14)));
        body.addView(group("相拥次数（没有就填 0）", count), top(dp(14)));
        body.addView(group("内容", details), top(dp(14)));

        LinearLayout buttons = row();
        buttons.setPadding(0, dp(18), 0, 0);
        View cancel = actionButton("取消", null, BLUE, BLUE_DARK, false, v -> closeEditDialog(null));
        View save = actionButton("保存", null, BLUE, BLUE_DARK, false, v -> {
            String d = date.getText().toString().trim();
            String t = title.getText().toString().trim();
            String de = details.getText().toString().trim();
            if (d.isEmpty() || t.isEmpty() || de.isEmpty()) { toast("请先把内容填完整"); return; }
            int c = 0; try { c = TextUtils.isEmpty(count.getText()) ? 0 : Integer.parseInt(count.getText().toString().trim()); } catch (Exception ignored) {}
            item.date = d; item.title = t; item.count = c; item.details = de; item.special = c == 0; saveRecords();
            closeEditDialog(() -> showDetail(item.id));
        });
        buttons.addView(cancel, weight(1));
        buttons.addView(space(dp(12), 0));
        buttons.addView(save, weight(1));
        body.addView(buttons, matchWrap());

        card.addView(scroll, matchWrap());
        attachDialog(dialog, overlay, card, BLUE);
        editDialog = dialog;
        dialog.show();
    }

    private void closeEditDialog(Runnable afterDismiss) {
        if (editDialog == null) { if (afterDismiss != null) afterDismiss.run(); return; }
        Dialog d = editDialog; editDialog = null;
        dismissWithAnimation(d, afterDismiss);
    }

    private void showDeleteDialog(Record item) {
        if (item == null) return;
        dismissDialogs();
        Dialog dialog = centerDialog();
        FrameLayout overlay = overlay();
        LinearLayout card = dialogCard(RED, Color.parseColor("#FFF2F4"), RED_DARK, true);
        card.setPadding(dp(18), dp(18), dp(18), dp(18));
        TextView title = text("删除这段记忆？", 20, RED_DARK, true);
        title.setGravity(Gravity.CENTER_HORIZONTAL);
        TextView msg = text("删除后不会再出现在列表中。", 14, MUTED, false);
        msg.setPadding(0, dp(8), 0, 0);
        msg.setGravity(Gravity.CENTER_HORIZONTAL);
        ImageView icon = iconView(new TrashDrawable(RED_DARK));
        LinearLayout iconWrap = new LinearLayout(this); iconWrap.setGravity(Gravity.CENTER_HORIZONTAL); iconWrap.addView(icon, fixed(dp(34), dp(34)));
        LinearLayout buttons = row();
        buttons.setPadding(0, dp(18), 0, 0);
        View cancel = actionButton("取消", null, RED, RED_DARK, false, v -> dialog.dismiss());
        View del = actionButton("确认删除", new TrashDrawable(Color.WHITE), RED, RED_DARK, true, v -> {
            for (int i = records.size() - 1; i >= 0; i--) {
                if (records.get(i).id == item.id) {
                    records.remove(i);
                    break;
                }
            }
            saveRecords();
            currentId = -1;
            dialog.dismiss();
            showHome(false);
        });
        buttons.addView(cancel, weight(1));
        buttons.addView(space(dp(12), 0));
        buttons.addView(del, weight(1));
        card.addView(iconWrap, matchWrap());
        card.addView(title, top(dp(14)));
        card.addView(msg, top(dp(4)));
        card.addView(buttons, top(dp(18)));
        attachDialog(dialog, overlay, card, RED);
        deleteDialog = dialog;
        dialog.show();
    }

    private void dismissDialogs() {
        if (editDialog != null) { editDialog.dismiss(); editDialog = null; }
        if (deleteDialog != null) { deleteDialog.dismiss(); deleteDialog = null; }
    }

    private Dialog centerDialog() {
        Dialog d = new Dialog(this, android.R.style.Theme_Material_Light_NoActionBar_Fullscreen);
        d.requestWindowFeature(Window.FEATURE_NO_TITLE);
        d.setCancelable(true);
        d.setCanceledOnTouchOutside(true);
        return d;
    }

    private FrameLayout overlay() {
        FrameLayout overlay = new FrameLayout(this);
        overlay.setBackgroundColor(Color.argb(170, 36, 28, 42));
        overlay.setAlpha(0f);
        return overlay;
    }

    private LinearLayout dialogCard(int border, int bg, int dark, boolean dashed) {
        LinearLayout card = column();
        card.setBackground(dashed ? dashedRound(border, bg, dp(24), dp(2), dp(9), dp(7)) : strokeRound(border, bg, dp(24), dp(2)));
        return card;
    }

    private void attachDialog(Dialog d, FrameLayout overlay, View card, int accent) {
        FrameLayout.LayoutParams lp = new FrameLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT, Gravity.CENTER);
        int m = dp(18);
        lp.leftMargin = m; lp.rightMargin = m; lp.topMargin = m; lp.bottomMargin = m;
        overlay.addView(card, lp);
        d.setContentView(overlay);
        Window w = d.getWindow();
        if (w != null) {
            w.setBackgroundDrawableResource(android.R.color.transparent);
            w.setLayout(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT);
            w.setSoftInputMode(WindowManager.LayoutParams.SOFT_INPUT_ADJUST_RESIZE);
        }
        card.setScaleX(0.94f); card.setScaleY(0.94f); card.setAlpha(0.98f);
        d.setOnShowListener(x -> { overlay.animate().alpha(1f).setDuration(180).start(); card.animate().scaleX(1f).scaleY(1f).alpha(1f).setDuration(220).setInterpolator(new DecelerateInterpolator(1.6f)).start(); });
    }

    private void dismissWithAnimation(Dialog d, Runnable after) {
        try {
            View content = d.findViewById(android.R.id.content);
            if (content != null) {
                content.animate().alpha(0f).setDuration(140).withEndAction(() -> { if (d.isShowing()) d.dismiss(); if (after != null) after.run(); }).start();
                return;
            }
        } catch (Exception ignored) {}
        if (d.isShowing()) d.dismiss();
        if (after != null) after.run();
    }

    private Drawable cardSurface(boolean flat) { return strokeRound(Color.parseColor("#E6DCEC"), SURFACE, dp(flat ? 18 : 20), dp(1)); }

    private int nextId() {
        int max = 100;
        for (Record r : records) if (r.id > max) max = r.id;
        return max + 1;
    }

    private int totalCount() {
        int sum = 0;
        for (Record r : records) sum += Math.max(0, r.count);
        return sum;
    }

    private int[] daysFrom(String dateText) {
        try {
            SimpleDateFormat f = new SimpleDateFormat("yyyy.MM.dd", Locale.CHINA);
            Date d = f.parse(dateText);
            Date now = new Date();
            long diff = now.getTime() - d.getTime();
            int days = (int) Math.floor(diff / 86400000d);
            int years = Math.max(0, getYear(now) - getYear(d));
            return new int[]{days, years};
        } catch (Exception e) {
            return new int[]{0, 0};
        }
    }

    private int getYear(Date d) {
        java.util.Calendar c = java.util.Calendar.getInstance();
        c.setTime(d);
        return c.get(java.util.Calendar.YEAR);
    }

    private void exportData() {
        try {
            String json = new JSONArray(toJsonList()).toString();
            String name = "OurVioletMemories_" + new SimpleDateFormat("yyyyMMdd_HHmmss", Locale.CHINA).format(new Date()) + ".json";
            if (Build.VERSION.SDK_INT >= 29) {
                ContentValues cv = new ContentValues();
                cv.put(MediaStore.Downloads.DISPLAY_NAME, name);
                cv.put(MediaStore.Downloads.MIME_TYPE, "application/json");
                cv.put(MediaStore.Downloads.RELATIVE_PATH, android.os.Environment.DIRECTORY_DOWNLOADS + "/OurVioletMemories");
                Uri uri = getContentResolver().insert(MediaStore.Downloads.EXTERNAL_CONTENT_URI, cv);
                if (uri == null) { toast("导出失败"); return; }
                OutputStream os = getContentResolver().openOutputStream(uri);
                if (os != null) { os.write(json.getBytes(StandardCharsets.UTF_8)); os.close(); toast("已导出到下载目录"); }
            } else {
                java.io.File dir = android.os.Environment.getExternalStoragePublicDirectory(android.os.Environment.DIRECTORY_DOWNLOADS);
                java.io.File f = new java.io.File(dir, name);
                java.io.FileOutputStream fos = new java.io.FileOutputStream(f);
                fos.write(json.getBytes(StandardCharsets.UTF_8));
                fos.close();
                toast("已导出到下载目录");
            }
        } catch (Exception e) {
            toast("导出失败：" + e.getMessage());
        }
    }

    private List<JSONObject> toJsonList() {
        List<JSONObject> out = new ArrayList<>();
        for (Record r : records) out.add(r.toJson());
        return out;
    }

    private void chooseImport() {
        Intent i = new Intent(Intent.ACTION_OPEN_DOCUMENT);
        i.addCategory(Intent.CATEGORY_OPENABLE);
        i.setType("application/json");
        startActivityForResult(i, REQ_IMPORT);
    }

    @Override protected void onActivityResult(int requestCode, int resultCode, Intent data) {
        super.onActivityResult(requestCode, resultCode, data);
        if (requestCode == REQ_IMPORT && resultCode == RESULT_OK && data != null) {
            Uri uri = data.getData();
            if (uri == null) return;
            try {
                InputStream is = getContentResolver().openInputStream(uri);
                if (is == null) return;
                ByteArrayOutputStream bos = new ByteArrayOutputStream();
                byte[] buf = new byte[4096];
                int n;
                while ((n = is.read(buf)) != -1) bos.write(buf, 0, n);
                is.close();
                String raw = new String(bos.toByteArray(), StandardCharsets.UTF_8);
                JSONArray arr = new JSONArray(raw);
                records.clear();
                for (int i = 0; i < arr.length(); i++) records.add(Record.from(arr.getJSONObject(i)));
                if (records.isEmpty()) records.addAll(defaultRecords());
                saveRecords();
                showHome(false);
                toast("导入成功");
            } catch (Exception e) {
                toast("导入失败：" + e.getMessage());
            }
        }
    }

    private void toast(String s) { Toast.makeText(this, s, Toast.LENGTH_SHORT).show(); }

    private LinearLayout column() { LinearLayout l = new LinearLayout(this); l.setOrientation(LinearLayout.VERTICAL); return l; }
    private LinearLayout row() { LinearLayout l = new LinearLayout(this); l.setOrientation(LinearLayout.HORIZONTAL); return l; }
    private View space(int w, int h) { View v = new View(this); v.setLayoutParams(new LinearLayout.LayoutParams(w, h)); return v; }
    private LinearLayout.LayoutParams wrap() { return new LinearLayout.LayoutParams(ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT); }
    private LinearLayout.LayoutParams matchWrap() { return new LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT); }
    private LinearLayout.LayoutParams weight(int w) { return new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, w); }
    private LinearLayout.LayoutParams top(int m) { LinearLayout.LayoutParams lp = matchWrap(); lp.topMargin = m; return lp; }
    private LinearLayout.LayoutParams fixed(int w, int h) { return new LinearLayout.LayoutParams(w, h); }

    private TextView text(String s, int sp, int color, boolean bold) {
        TextView t = new TextView(this);
        t.setText(s);
        t.setTextColor(color);
        t.setTextSize(TypedValue.COMPLEX_UNIT_SP, sp);
        t.setTypeface(android.graphics.Typeface.create("sans-serif-medium", bold ? android.graphics.Typeface.BOLD : android.graphics.Typeface.NORMAL));
        t.setLineSpacing(0, 1.1f);
        return t;
    }

    private TextView pill(String s, int bg, int color) {
        TextView t = text(s, 12, color, true);
        t.setPadding(dp(12), dp(7), dp(12), dp(7));
        t.setBackground(round(bg, dp(18)));
        return t;
    }

    private View statCell(TextView value, String label) {
        LinearLayout l = column();
        l.setPadding(dp(16), dp(14), dp(16), dp(14));
        l.setBackground(cardSurface(true));
        l.addView(value, matchWrap());
        TextView lab = text(label, 12, MUTED, false);
        lab.setPadding(0, dp(4), 0, 0);
        l.addView(lab, matchWrap());
        return l;
    }

    private TextView submitButton(String label, int bg, int dark) {
        TextView t = text(label, 15, Color.WHITE, true);
        t.setGravity(Gravity.CENTER);
        t.setPadding(dp(18), dp(14), dp(18), dp(14));
        t.setBackground(round(bg, dp(20)));
        return t;
    }

    private View actionButton(String label, Drawable icon, int bg, int dark, boolean dashed, View.OnClickListener click) {
        TextView t = text(label, 15, dark, true);
        t.setGravity(Gravity.CENTER_VERTICAL);
        t.setPadding(dp(16), dp(14), dp(16), dp(14));
        if (icon != null) {
            icon.setBounds(0, 0, dp(18), dp(18));
            t.setCompoundDrawables(icon, null, null, null);
            t.setCompoundDrawablePadding(dp(8));
        }
        t.setBackground(dashed ? dashedRound(dark, Color.WHITE, dp(18), dp(2), dp(8), dp(6)) : strokeRound(bg, Color.WHITE, dp(18), dp(2)));
        t.setOnClickListener(click);
        return t;
    }

    private View backupButton(String label, int iconRes, int color, boolean fill, boolean dashed, View.OnClickListener click) {
        TextView t = text(label, 14, color, true);
        t.setGravity(Gravity.CENTER_VERTICAL);
        t.setPadding(dp(16), dp(14), dp(16), dp(14));
        t.setBackground(strokeRound(color, Color.WHITE, dp(18), dp(2)));
        t.setOnClickListener(click);
        t.setCompoundDrawablesWithIntrinsicBounds(iconRes, 0, 0, 0);
        t.setCompoundDrawablePadding(dp(8));
        return t;
    }

    private TextView iconButton(String label, int iconRes, int color, boolean fill) {
        TextView t = text(label, 14, color, true);
        t.setPadding(dp(8), dp(8), dp(8), dp(8));
        t.setCompoundDrawablesWithIntrinsicBounds(iconRes, 0, 0, 0);
        t.setCompoundDrawablePadding(dp(8));
        return t;
    }

    private ImageView iconView(Drawable drawable) {
        ImageView view = new ImageView(this);
        view.setImageDrawable(drawable);
        view.setScaleType(ImageView.ScaleType.CENTER_INSIDE);
        return view;
    }
    private EditText input(String hint, String ph, int type) {
        EditText e = new EditText(this);
        e.setHint(ph);
        e.setTextColor(TEXT);
        e.setHintTextColor(MUTED);
        e.setInputType(type);
        e.setPadding(dp(16), dp(14), dp(16), dp(14));
        e.setBackground(strokeRound(Color.parseColor("#D9CFE4"), Color.WHITE, dp(18), dp(1)));
        return e;
    }

    private View group(String label, View field) {
        LinearLayout wrap = column();
        TextView t = text(label, 13, MUTED, true);
        t.setPadding(0, 0, 0, dp(8));
        wrap.addView(t, matchWrap());
        wrap.addView(field, matchWrap());
        return wrap;
    }

    private View nav(String title, Runnable back) {
        LinearLayout l = row();
        l.setGravity(Gravity.CENTER_VERTICAL);
        TextView b = iconButton("返回", android.R.drawable.ic_menu_revert, ACCENT_DARK, false);
        b.setOnClickListener(v -> back.run());
        TextView t = text(title, 20, TEXT, true);
        l.addView(b, wrap());
        l.addView(space(dp(10), 0));
        l.addView(t, wrap());
        return l;
    }



    private String excerpt(String s) {
        if (TextUtils.isEmpty(s)) return "";
        String x = s.replace('\n', ' ').trim();
        return x.length() > 48 ? x.substring(0, 48) + "…" : x;
    }



    private Drawable round(int color, int radius) { return strokeRound(color, color, radius, 0); }
    private Drawable strokeRound(int stroke, int bg, int radius, int width) { return dashedRound(stroke, bg, radius, width, 0, 0); }
    private Drawable dashedRound(int stroke, int bg, int radius, int width, int dashW, int dashG) {
        android.graphics.drawable.GradientDrawable d = new android.graphics.drawable.GradientDrawable();
        d.setColor(bg); d.setCornerRadius(radius); d.setStroke(Math.max(1, width), stroke, dashW, dashG); return d;
    }
    private int dp(int v) { return Math.round(v * getResources().getDisplayMetrics().density); }

    private final String[] quotes = new String[] {
            "把普通的日子过成值得反复回味的样子。",
            "有你在的地方，时间会变得很慢。",
            "那些细小的瞬间，拼起来就是我们。",
            "今天也想认真喜欢你。",
            "每一次靠近，都是新的纪念日。"
    };

    private static class Record {
        int id; String date; String title; String details; int count; boolean special;
        Record(int id, String date, String title, String details, int count, boolean special) { this.id = id; this.date = date; this.title = title; this.details = details; this.count = count; this.special = special; }
        JSONObject toJson() {
            JSONObject o = new JSONObject();
            try { o.put("id", id); o.put("date", date); o.put("title", title); o.put("details", details); o.put("count", count); o.put("special", special); } catch (Exception ignored) {}
            return o;
        }
        static Record from(JSONObject o) {
            return new Record(o.optInt("id"), o.optString("date"), o.optString("title"), o.optString("details"), o.optInt("count", 0), o.optBoolean("special", false));
        }
    }

    private static class PencilDrawable extends Drawable {
        private final int color; PencilDrawable(int c) { color = c; }
        @Override public void draw(Canvas canvas) {
            Paint p = new Paint(Paint.ANTI_ALIAS_FLAG); p.setColor(color); p.setStyle(Paint.Style.STROKE); p.setStrokeWidth(4f); p.setStrokeCap(Paint.Cap.ROUND); p.setStrokeJoin(Paint.Join.ROUND);
            float w = getBounds().width(), h = getBounds().height();
            canvas.save(); canvas.translate(getBounds().left, getBounds().top);
            canvas.drawLine(w*0.20f, h*0.78f, w*0.74f, h*0.24f, p);
            canvas.drawLine(w*0.66f, h*0.18f, w*0.84f, h*0.36f, p);
            canvas.drawLine(w*0.18f, h*0.80f, w*0.28f, h*0.70f, p);
            canvas.restore();
        }
        @Override public void setAlpha(int alpha) {}
        @Override public void setColorFilter(android.graphics.ColorFilter colorFilter) {}
        @Override public int getOpacity() { return android.graphics.PixelFormat.TRANSLUCENT; }
    }

    private static class TrashDrawable extends Drawable {
        private final int color; TrashDrawable(int c) { color = c; }
        @Override public void draw(Canvas canvas) {
            Paint p = new Paint(Paint.ANTI_ALIAS_FLAG); p.setColor(color); p.setStyle(Paint.Style.STROKE); p.setStrokeWidth(4f); p.setStrokeCap(Paint.Cap.ROUND); p.setStrokeJoin(Paint.Join.ROUND);
            float w = getBounds().width(), h = getBounds().height();
            canvas.save(); canvas.translate(getBounds().left, getBounds().top);
            canvas.drawRect(w*0.28f, h*0.32f, w*0.72f, h*0.78f, p);
            canvas.drawLine(w*0.24f, h*0.26f, w*0.76f, h*0.26f, p);
            canvas.drawLine(w*0.38f, h*0.18f, w*0.62f, h*0.18f, p);
            canvas.drawLine(w*0.40f, h*0.40f, w*0.40f, h*0.68f, p);
            canvas.drawLine(w*0.50f, h*0.40f, w*0.50f, h*0.68f, p);
            canvas.drawLine(w*0.60f, h*0.40f, w*0.60f, h*0.68f, p);
            canvas.restore();
        }
        @Override public void setAlpha(int alpha) {}
        @Override public void setColorFilter(android.graphics.ColorFilter colorFilter) {}
        @Override public int getOpacity() { return android.graphics.PixelFormat.TRANSLUCENT; }
    }
}
