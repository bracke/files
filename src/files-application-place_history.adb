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

   --  A message to the service that keeps the record, without its values.
   function Call (Object, Method : String) return Files.Types.String_Vectors.Vector is
      Result : Files.Types.String_Vectors.Vector;
   begin
      Result.Append (To_Unbounded_String ("--session"));
      Result.Append (To_Unbounded_String ("--type=method_call"));
      Result.Append (To_Unbounded_String ("--dest=org.kde.ActivityManager"));
      Result.Append (To_Unbounded_String (Object));
      Result.Append (To_Unbounded_String ("org.kde.ActivityManager." & Method));
      return Result;
   end Call;

   --  The program, by its desktop entry.
   Program : constant String := "string:" & Files.Application.Window_System.Desktop_Name;

   function Message (Folder : String) return Files.Types.String_Vectors.Vector is
      Result : Files.Types.String_Vectors.Vector :=
        Call ("/ActivityManager/Resources", "Resources.RegisterResourceEvent");
   begin
      --  The program; no window; the folder; and that it was used, once
      --  (KActivities' Accessed).
      Result.Append (To_Unbounded_String (Program));
      Result.Append (To_Unbounded_String ("uint32:0"));
      Result.Append (To_Unbounded_String ("string:" & Folder));
      Result.Append (To_Unbounded_String ("uint32:0"));
      return Result;
   end Message;

   function Forget_Message return Files.Types.String_Vectors.Vector is
      Result : Files.Types.String_Vectors.Vector :=
        Call ("/ActivityManager/Resources/Scoring", "ResourcesScoring.DeleteStatsForResource");
   begin
      --  In every activity; the program; whatever it used.
      Result.Append (To_Unbounded_String ("string::any"));
      Result.Append (To_Unbounded_String (Program));
      Result.Append (To_Unbounded_String ("string:*"));
      return Result;
   end Forget_Message;

   procedure Send (Message : Files.Types.String_Vectors.Vector) is
      Arguments : Hostkit.String_Vectors.Vector;
      Started   : Boolean;
      pragma Unreferenced (Started);
   begin
      for Argument of Message loop
         Arguments.Append (Argument);
      end loop;
      Started := Hostkit.Process.Launch (Hostkit.Process.Locate (Sender), Arguments);
   end Send;

   procedure Note (Folder : String) is
   begin
      Send (Message (Folder));
   end Note;

   procedure Forget is
   begin
      Send (Forget_Message);
   end Forget;

end Files.Application.Place_History;
