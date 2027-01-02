with Files.Operations.Archives;
with Files_Suite.Operation_Commands;
with Files.UI_Types;
with Files.Operation_Results;
with Files.Protocol_Names;
with Files.Items;
with Files.File_Identities.Testing;
with Ada.Directories;
with Interfaces;
with Ada.Strings;
with Ada.Strings.Fixed;
with Ada.Strings.Unbounded;
with Ada.Strings.UTF_Encoding.Wide_Wide_Strings;
with AUnit;
with AUnit.Assertions;
with AUnit.Test_Cases;
with Project_Tools.Files;
with Zlib;
with Hostkit.Host;
with Files.Operations.Archives.Extraction;
with Files.Controller;
with Files.Commands;
with Files.File_System;
with Files.Model;
with Files.Model.Selection;
with Files.Model.History;
with Files.Operations;
with Files.Settings;
with Files.Types;
with Files_Suite.Support;
with Files_Suite.Operations_Support;
with Files_Suite.Support.Guards;
with Files_Suite.Support.Images;
with Files_Suite.Support.Disk;
with Files_Suite.Support.Models;

package body Files_Suite.Archives is

   --  The command entry points the tests drive, by a short name.
   package Operation_Commands renames Files_Suite.Operation_Commands;

   use Ada.Strings.Unbounded;
   use AUnit.Assertions;
   use type Ada.Directories.File_Kind;
   use type Hostkit.Host.Kind;
   use type Files.Operation_Results.Operation_Status;
   use type Files.Operations.Archives.Archive_Format;
   use type Files.Types.Item_Kind;
   use type Files.UI_Types.Search_Scope;
   use Files_Suite.Support;
   use Files_Suite.Support.Models;
   use Files_Suite.Support.Disk;
   use Files_Suite.Support.Images;
   use Files_Suite.Support.Guards;
   use Files_Suite.Operations_Support;

   type Archives_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding function Name (T : Archives_Test_Case) return AUnit.Message_String;
   overriding procedure Register_Tests (T : in out Archives_Test_Case);

   procedure Test_Archive_Completeness (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Recent_Archive_Destinations (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Empty_Archive_Directories (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Compress_Same_Names (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Zip_Entries_From_End_Record (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Compress_Selected_Operation (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Extract_Selected_Operation (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Background_Archive_Cancel (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Zstandard_Archives (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Protected_Archives (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Extract_Entry (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Add_To_Archive (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_New_Protected_Archive (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  Encrypt makes a 7z archive whose files and names need the password.
   procedure Test_Encrypt (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding function Name (T : Archives_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("files archives");
   end Name;

   overriding procedure Register_Tests (T : in out Archives_Test_Case) is
   begin
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Compress_Same_Names'Access,
         "Compressing two same-named items keeps both");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Zip_Entries_From_End_Record'Access,
         "zip entries are read from the end of central directory record");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Compress_Selected_Operation'Access, "compress selected items into zip and 7z archives");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Extract_Selected_Operation'Access, "extract selected archive into a new folder");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Zstandard_Archives'Access, "Zstandard archives are written, extracted and refused");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Protected_Archives'Access, "a protected archive asks for its password and is extracted with it");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Background_Archive_Cancel'Access,
         "a background extraction or compression cancelled part-way keeps only what was published");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Archive_Completeness'Access,
         "archives fail instead of silently omitting selected sources");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Recent_Archive_Destinations'Access,
         "Recent archives publish beside their sources and preserve the working directory");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Empty_Archive_Directories'Access, "ZIP and 7z preserve nested empty and directory-only selections");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Extract_Entry'Access, "one file or folder of an archive is extracted alone");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Add_To_Archive'Access, "items are added to an archive of every kind, which keeps what it holds");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_New_Protected_Archive'Access, "a new archive is given a password typed twice");
      AUnit.Test_Cases.Registration.Register_Routine
        (T, Test_Encrypt'Access, "an encrypted file hides its name too, and opens with its password");
   end Register_Tests;

   procedure Test_Extract_Entry (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;
   procedure Test_Add_To_Archive (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;
   procedure Test_New_Protected_Archive (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Encrypt (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Compress_Same_Names (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Zip_Entries_From_End_Record (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Empty_Archive_Directories (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Archive_Completeness (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Recent_Archive_Destinations (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Compress_Selected_Operation (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Zstandard_Archives (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Protected_Archives (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Extract_Selected_Operation (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   procedure Test_Background_Archive_Cancel (T : in out AUnit.Test_Cases.Test_Case'Class) is separate;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := new AUnit.Test_Suites.Test_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Archives_Test_Case));
      return Result;
   end Suite;

end Files_Suite.Archives;
