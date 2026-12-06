using System;
using System.Collections.Generic;
using System.Drawing;
using System.Management;
using System.Windows.Forms;

class BiosItem
{
    public string Name;
    public string Current;
    public string[] Options;
    public string OptionsStr;
    public string Status;
    public bool Editable;
}

class L1BiosForm : Form
{
    DataGridView grid = new DataGridView();
    TextBox txtFilter = new TextBox();
    Label lblStatus = new Label();
    List<BiosItem> allData = new List<BiosItem>();

    L1BiosForm()
    {
        Text = "Lenovo L1 BIOS Settings";
        Size = new Size(920, 620);
        MinimumSize = new Size(760, 480);
        StartPosition = FormStartPosition.CenterScreen;
        Font = new Font("Segoe UI", 9.5f);

        var top = new Panel { Dock = DockStyle.Top, Height = 44 };
        var lblF = new Label { Text = "Filter:", AutoSize = true, Location = new Point(10, 12) };
        txtFilter.Location = new Point(55, 9);
        txtFilter.Width = 250;
        txtFilter.TextChanged += (s, e) => PopulateGrid();
        var lblN = new Label
        {
            Text = "Password & 1-option settings are read-only. Reboot after Apply.",
            ForeColor = Color.DimGray,
            AutoSize = true,
            Location = new Point(320, 12)
        };
        top.Controls.AddRange(new Control[] { lblF, txtFilter, lblN });

        grid.Dock = DockStyle.Fill;
        grid.AllowUserToAddRows = false;
        grid.AllowUserToDeleteRows = false;
        grid.RowHeadersVisible = false;
        grid.SelectionMode = DataGridViewSelectionMode.FullRowSelect;
        grid.AutoSizeColumnsMode = DataGridViewAutoSizeColumnsMode.Fill;
        grid.BackgroundColor = Color.White;
        grid.EditMode = DataGridViewEditMode.EditOnEnter;

        grid.Columns.Add(new DataGridViewTextBoxColumn { HeaderText = "Setting", ReadOnly = true, FillWeight = 28 });
        grid.Columns.Add(new DataGridViewTextBoxColumn { HeaderText = "Current Value", ReadOnly = true, FillWeight = 22 });
        grid.Columns.Add(new DataGridViewTextBoxColumn { HeaderText = "New Value", FillWeight = 22 });
        grid.Columns.Add(new DataGridViewTextBoxColumn { HeaderText = "Status", ReadOnly = true, FillWeight = 16 });
        grid.Columns.Add(new DataGridViewTextBoxColumn { HeaderText = "Valid Options", ReadOnly = true, FillWeight = 26 });

        var bottom = new Panel { Dock = DockStyle.Bottom, Height = 48 };
        lblStatus.Text = "Ready.";
        lblStatus.AutoSize = true;
        lblStatus.Location = new Point(12, 15);

        var btnRef = new Button { Text = "Refresh", Width = 90, Height = 28, Anchor = AnchorStyles.Right | AnchorStyles.Top, Location = new Point(570, 10) };
        var btnRst = new Button { Text = "Reset Pending", Width = 108, Height = 28, Anchor = AnchorStyles.Right | AnchorStyles.Top, Location = new Point(668, 10) };
        var btnApp = new Button { Text = "Apply Changes", Width = 112, Height = 28, Anchor = AnchorStyles.Right | AnchorStyles.Top, Location = new Point(784, 10) };

        btnRef.Click += (s, e) => LoadData();
        btnRst.Click += (s, e) => PopulateGrid();
        btnApp.Click += (s, e) => ApplyChanges();

        bottom.Controls.AddRange(new Control[] { lblStatus, btnRef, btnRst, btnApp });
        Controls.AddRange(new Control[] { grid, top, bottom });
        Shown += (s, e) => LoadData();
    }

    static List<BiosItem> QueryBios()
    {
        var list = new List<BiosItem>();
        ManagementObject selObj = null;
        using (var selSearcher = new ManagementObjectSearcher(@"root\wmi", "SELECT * FROM Lenovo_GetBiosSelections"))
            foreach (ManagementObject o in selSearcher.Get()) { selObj = o; break; }

        using (var searcher = new ManagementObjectSearcher(@"root\wmi", "SELECT CurrentSetting FROM Lenovo_BiosSetting"))
        {
            foreach (ManagementObject obj in searcher.Get())
            {
                var raw = obj["CurrentSetting"] as string;
                if (string.IsNullOrEmpty(raw)) continue;
                var idx = raw.IndexOf(',');
                if (idx <= 0) continue;

                var name = raw.Substring(0, idx).Trim();
                var cur = raw.Substring(idx + 1).Trim();
                string optsRaw = "";
                if (selObj != null)
                {
                    var inParams = selObj.GetMethodParameters("GetBiosSelections");
                    inParams["Item"] = name;
                    var outParams = selObj.InvokeMethod("GetBiosSelections", inParams, null);
                    optsRaw = outParams["Selections"] as string ?? "";
                }

                var optsList = new List<string>();
                foreach (var p in optsRaw.Split(','))
                {
                    var t = p.Trim();
                    if (t.Length > 0) optsList.Add(t);
                }

                bool isPwd = name.IndexOf("Password", StringComparison.OrdinalIgnoreCase) >= 0;
                bool isBoot = name == "UEFI";
                bool isLocked = !isBoot && optsList.Count <= 1;

                list.Add(new BiosItem
                {
                    Name = name,
                    Current = cur,
                    Options = optsList.ToArray(),
                    OptionsStr = string.Join(", ", optsList),
                    Status = isPwd ? "Protected (Password)" : (isLocked ? "Locked (Read-Only)" : (isBoot ? "Editable (Order)" : "Editable")),
                    Editable = !isPwd && !isLocked
                });
            }
        }
        return list;
    }

    void LoadData()
    {
        try { allData = QueryBios(); PopulateGrid(); }
        catch (Exception ex) { MessageBox.Show("Failed to query BIOS WMI: " + ex.Message, "Error", MessageBoxButtons.OK, MessageBoxIcon.Error); }
    }

    void PopulateGrid()
    {
        grid.Rows.Clear();
        var f = txtFilter.Text.Trim().ToLowerInvariant();
        int shown = 0;
        foreach (var item in allData)
        {
            if (f.Length > 0 && !item.Name.ToLowerInvariant().Contains(f) && !item.Current.ToLowerInvariant().Contains(f))
                continue;
            int r = grid.Rows.Add(item.Name, item.Current, item.Current, item.Status, item.OptionsStr);
            var row = grid.Rows[r];
            row.Tag = item;
            if (item.Editable && item.Name != "UEFI" && item.Options.Length > 1)
            {
                var combo = new DataGridViewComboBoxCell();
                combo.Items.AddRange(item.Options);
                if (Array.IndexOf(item.Options, item.Current) >= 0) combo.Value = item.Current;
                row.Cells[2] = combo;
            }
            else if (!item.Editable)
            {
                row.Cells[2].ReadOnly = true;
                row.DefaultCellStyle.ForeColor = Color.Gray;
                row.DefaultCellStyle.BackColor = Color.WhiteSmoke;
            }
            shown++;
        }
        lblStatus.Text = string.Format("Showing {0} of {1} BIOS settings.", shown, allData.Count);
    }

    void ApplyChanges()
    {
        grid.EndEdit();
        var changes = new List<string[]>();
        foreach (DataGridViewRow row in grid.Rows)
        {
            var item = row.Tag as BiosItem;
            if (item == null || !item.Editable) continue;
            var nv = Convert.ToString(row.Cells[2].Value);
            if (nv != item.Current) changes.Add(new[] { item.Name, item.Current, nv });
        }
        if (changes.Count == 0) { MessageBox.Show("No settings were changed.", "Info", MessageBoxButtons.OK, MessageBoxIcon.Information); return; }

        var msg = "Apply the following BIOS changes?\n\n";
        foreach (var c in changes) msg += string.Format("- {0}: {1} -> {2}\n", c[0], c[1], c[2]);
        msg += "\nA reboot may be required for changes to take effect.";
        if (MessageBox.Show(msg, "Confirm BIOS Changes", MessageBoxButtons.YesNo, MessageBoxIcon.Warning) != DialogResult.Yes) return;

        try
        {
            ManagementObject setObj = null, saveObj = null;
            using (var s1 = new ManagementObjectSearcher(@"root\wmi", "SELECT * FROM Lenovo_SetBiosSetting"))
                foreach (ManagementObject o in s1.Get()) { setObj = o; break; }
            using (var s2 = new ManagementObjectSearcher(@"root\wmi", "SELECT * FROM Lenovo_SaveBiosSettings"))
                foreach (ManagementObject o in s2.Get()) { saveObj = o; break; }

            var results = new List<string>();
            foreach (var c in changes)
            {
                var p = setObj.GetMethodParameters("SetBiosSetting");
                p["parameter"] = c[0] + "," + c[2];
                var r = setObj.InvokeMethod("SetBiosSetting", p, null);
                results.Add(c[0] + ": " + r["return"]);
            }
            var sp = saveObj.GetMethodParameters("SaveBiosSettings");
            sp["parameter"] = "";
            var sr = saveObj.InvokeMethod("SaveBiosSettings", sp, null);
            results.Add("SaveBiosSettings: " + sr["return"]);

            MessageBox.Show(string.Join("\n", results), "BIOS Update Result", MessageBoxButtons.OK, MessageBoxIcon.Information);
            LoadData();
        }
        catch (Exception ex) { MessageBox.Show("Error applying BIOS settings: " + ex.Message, "Error", MessageBoxButtons.OK, MessageBoxIcon.Error); }
    }

    [STAThread]
    static int Main(string[] args)
    {
        if (args.Length > 0 && args[0] == "--test")
        {
            var d = QueryBios();
            int ed = 0, pr = 0, lk = 0;
            foreach (var x in d) { if (x.Editable) ed++; else if (x.Status.StartsWith("Protected")) pr++; else lk++; }
            MessageBox.Show(string.Format("Loaded {0} settings (Editable: {1}, Protected: {2}, Locked: {3})", d.Count, ed, pr, lk), "L1BiosSettings --test");
            return 0;
        }
        Application.EnableVisualStyles();
        Application.Run(new L1BiosForm());
        return 0;
    }
}
