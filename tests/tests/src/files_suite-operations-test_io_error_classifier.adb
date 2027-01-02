with Files.IO.Errors.Testing;
with Hostkit.Errors;
separate (Files_Suite.Operations)
   procedure Test_Io_Error_Classifier (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      use Files.IO.Errors;
      use Files.IO.Errors.Testing;
      use all type Hostkit.Errors.Cause;
      Fallback : constant String := "error.copy.failed";

      procedure Expect (Code : Integer; Key : String; Name : String) is
      begin
         Assert_Equal (Key_For_Errno (Code, Fallback), Key, Name & " names its cause");
      end Expect;
   begin
      Assert_Equal (Key_Of (No_Space), "error.io.no_space", "a full disk has its key");
      Assert_Equal (Key_Of (Quota_Exceeded), "error.io.no_space", "a full quota reads as no space");
      Assert_Equal (Key_Of (Permission_Denied), "error.io.denied", "a refusal has its key");
      Assert_Equal (Key_Of (Not_Permitted), "error.io.denied", "a missing privilege reads as denied");
      Assert_Equal (Key_Of (Read_Only_Filesystem), "error.io.read_only", "a read-only mount has its key");
      Assert_Equal (Key_Of (Busy), "error.io.busy", "a busy device has its key");
      Assert_Equal (Key_Of (Text_Busy), "error.io.busy", "a running program reads as busy");
      Assert_Equal (Key_Of (Name_Too_Long), "error.io.name_too_long", "a long name has its key");
      --  A link limit is told apart for the copy alone: it names no message,
      --  so its errno reads as the caller's own key.
      Assert_Equal (Key_Of (Too_Many_Links), "", "a link limit names no message");
      Assert_Equal (Key_Of (Already_Exists), "", "nor does a taken name");
      if Hostkit.Errors.Code_Of (Too_Many_Links) /= 0 then
         Expect (Hostkit.Errors.Code_Of (Too_Many_Links), Fallback, "EMLINK");
      end if;
      for Item in Cause loop
         if Item not in Too_Many_Links | Already_Exists then
            if Hostkit.Errors.Code_Of (Item) /= 0 then
               Expect (Hostkit.Errors.Code_Of (Item), Key_Of (Item), Cause'Image (Item));
            end if;
            Assert
              (Is_Cause_Key (Ada.Strings.Unbounded.To_Unbounded_String (Key_Of (Item))),
               Cause'Image (Item) & " key is a cause key");
            Assert (Files.Localization.Text (Key_Of (Item)) /= Key_Of (Item), Key_Of (Item) & " is localized");
         end if;
      end loop;
      case Hostkit.Host.Current is
         when Hostkit.Host.Linux =>
            Expect (28, "error.io.no_space", "ENOSPC");
            Expect (122, "error.io.no_space", "EDQUOT");
            Expect (13, "error.io.denied", "EACCES");
            Expect (1, "error.io.denied", "EPERM");
            Expect (30, "error.io.read_only", "EROFS");
            Expect (16, "error.io.busy", "EBUSY");
            Expect (26, "error.io.busy", "ETXTBSY");
            Expect (36, "error.io.name_too_long", "ENAMETOOLONG");
         when Hostkit.Host.MacOS =>
            Expect (69, "error.io.no_space", "EDQUOT");
            Expect (63, "error.io.name_too_long", "ENAMETOOLONG");
         when Hostkit.Host.Windows =>
            Expect (38, "error.io.name_too_long", "ENAMETOOLONG");
            Expect (139, "error.io.busy", "ETXTBSY");
         when Hostkit.Host.Unsupported =>
            null;
      end case;
      --  ENOENT and EEXIST are 2 and 17 on every host: causes the caller
      --  already tells apart, so they keep its key.
      Assert_Equal (Key_For_Errno (0, Fallback), Fallback, "no errno keeps the generic key");
      Assert_Equal (Key_For_Errno (2, Fallback), Fallback, "a missing entry keeps the generic key");
      Assert_Equal (Key_For_Errno (17, Fallback), Fallback, "an existing entry keeps the generic key");
      Assert_Equal (Key_For_Errno (-1, Fallback), Fallback, "an impossible errno keeps the generic key");
      Assert
        (not Is_Cause_Key (Ada.Strings.Unbounded.To_Unbounded_String (Fallback)), "a generic key is not a cause key");

      Reset;
      Assert_Equal (Last_Code, 0, "Reset forgets the recorded code");
      Assert_Equal (Key_For_Last (Fallback), Fallback, "nothing recorded keeps the generic key");
      Record_Code (Hostkit.Errors.Code_Of (Permission_Denied));
      Record_Code (0);
      Assert_Equal (Key_For_Last (Fallback), "error.io.denied", "a zero code keeps the recorded cause");
      Record_Code (Hostkit.Errors.Code_Of (No_Space));
      Assert_Equal (To_String (Error_Key (Fallback)), "error.io.no_space", "the last recorded cause wins");
      Note_Differs;
      Assert_Equal (Key_For_Last (Fallback), "error.io.copy_differs", "a copy that differs has its key");
      Assert
        (Is_Cause_Key (Ada.Strings.Unbounded.To_Unbounded_String ("error.io.copy_differs")), "which is a cause key");
      Assert (Files.Localization.Text ("error.io.copy_differs") /= "error.io.copy_differs", "and is localized");
      Reset;
      Assert_Equal (Key_For_Last (Fallback), Fallback, "Reset ends the operation's cause");
   end Test_Io_Error_Classifier;
