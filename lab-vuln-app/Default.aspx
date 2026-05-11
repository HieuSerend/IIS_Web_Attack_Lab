<%@ Page Language="C#" EnableViewStateMac="false" EnableEventValidation="false" %>
<script runat="server">
protected void Upload_Click(object sender, EventArgs e)
{
    if (FileUpload1.HasFile)
    {
        string save = Server.MapPath("~/uploads/") + FileUpload1.FileName;
        FileUpload1.SaveAs(save);
        Status.Text = "Uploaded: <a href='uploads/" + FileUpload1.FileName + "'>"
                    + FileUpload1.FileName + "</a>";
    }
    else
    {
        Status.Text = "Chưa chọn file.";
    }
}
</script>
<!DOCTYPE html>
<html>
<head>
    <title>Lab Upload (vulnerable)</title>
    <style>
        body { font-family: sans-serif; max-width: 640px; margin: 40px auto; }
        h1   { color: #c0392b; }
        .warn{ background:#fff3cd; padding:8px; border:1px solid #f1c40f; }
    </style>
</head>
<body>
    <h1>Document Upload</h1>
    <form id="form1" runat="server" enctype="multipart/form-data">
        <asp:FileUpload  ID="FileUpload1" runat="server" />
        <asp:Button      ID="btnUpload"   runat="server" Text="Upload" OnClick="Upload_Click" />
        <hr />
        <asp:Label       ID="Status"      runat="server" ForeColor="DarkGreen" />
    </form>
</body>
</html>
