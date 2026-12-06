package com.abulhasan.cashbook.widgets

import android.app.Activity
import android.app.AlertDialog
import android.appwidget.AppWidgetManager
import android.content.Intent
import android.os.Bundle
import java.time.LocalDate

/**
 * "Which account?", asked by Android when the one-account widget (W8) is put on
 * the home screen. It lists names only, which the widgets show anyway. Android
 * needs it open to other apps; all it can do is choose for a widget.
 */
class AccountChooser : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val widget = intent.getIntExtra(
            AppWidgetManager.EXTRA_APPWIDGET_ID,
            AppWidgetManager.INVALID_APPWIDGET_ID,
        )
        // Closing without a choice leaves the widget off the screen.
        setResult(RESULT_CANCELED, answer(widget))
        // Only for a widget that really is this one.
        val mine = AppWidgetManager.getInstance(this).getAppWidgetInfo(widget)
        if (mine?.provider?.className != AccountWidget::class.java.name) {
            finish()
            return
        }
        val accounts = WidgetData.shown(WidgetStore.read(this), LocalDate.now()).accounts
        val box = AlertDialog.Builder(this, android.R.style.Theme_DeviceDefault_Dialog_Alert)
            .setOnCancelListener { finish() }
        if (accounts.isEmpty()) {
            box.setMessage("Open Cash Book once first, then add this widget.")
                .setPositiveButton("OK") { _, _ -> finish() }
        } else {
            box.setTitle("Which account?")
                .setItems(accounts.map { it.name }.toTypedArray()) { _, i ->
                    WidgetStore.choose(this, widget, accounts[i].id)
                    CashWidget.refreshAll(this)
                    setResult(RESULT_OK, answer(widget))
                    finish()
                }
        }
        box.show()
    }

    private fun answer(widget: Int) =
        Intent().putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, widget)
}
