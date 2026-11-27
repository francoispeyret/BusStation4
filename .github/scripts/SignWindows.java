import com.ssl.code.signing.tool.CodeSignTool;

class SignWindows {
    public static void main(String[] args) {
        CodeSignTool.main(new String[] {
            "sign", "-input_file_path=" + args[0], "-override=true",
            "-username=" + System.getenv("ESIGNER_USERNAME"),
            "-password=" + System.getenv("ESIGNER_PASSWORD"),
            "-credential_id=" + System.getenv("ESIGNER_CREDENTIAL_ID"),
            "-totp_secret=" + System.getenv("ESIGNER_TOTP_SECRET")
        });
    }
}
