with Ada.Strings.Fixed;
with Ada.Strings.Unbounded;

with Files.Application.Window_System;
with Files.Environment;

with Hostkit;
with Hostkit.Process;

package body Files.Application.Place_History is

   use Ada.Strings.Unbounded;

   --  The program that sends a D-Bus message; it prints nothing for one it
   --  asks no reply to.
   Sender : constant String := "dbus-send";

   function Is_Kde (Desktops : String) return Boolean is
     (Ada.Strings.Fixed.Index (":" & Desktops & ":", ":KDE:") > 0);

   function Is_Kept return Boolean is
     (Is_Kde (Files.Environment.Value ("XDG_CURRENT_DESKTOP")) and then Hostkit.Process.Locate (Sender) /= "");

   function Message (Folder : String) return Files.Types.String_Vectors.Vector is
      Result : Files.Types.String_Vectors.Vector;

      procedure Add (Text : String) is
      begin
         Result.Append (To_Unbounded_String (Text));
      end Add;
   begin
      Add ("--session");
      Add ("--type=method_call");
      Add ("--dest=org.kde.ActivityManager");
      Add ("/ActivityManager/Resources");
      Add ("org.kde.ActivityManager.Resources.RegisterResourceEvent");
      --  The program, by its desktop entry; no window; the folder; and that
      --  it was used, once (KActivities' Accessed).
      Add ("string:" & Files.Application.Window_System.Desktop_Name);
      Add ("uint32:0");
      Add ("string:" & Folder);
      Add ("uint32:0");
      return Result;
   end Message;

   procedure Note (Folder : String) is
      Arguments : Hostkit.String_Vectors.Vector;
      Started   : Boolean;
      pragma Unreferenced (Started);
   begin
      for Argument of Message (Folder) loop
         Arguments.Append (Argument);
      end loop;
      Started := Hostkit.Process.Launch (Hostkit.Process.Locate (Sender), Arguments);
   end Note;

end Files.Application.Place_History;
