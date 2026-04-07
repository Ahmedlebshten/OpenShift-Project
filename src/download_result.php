<?php
require_once __DIR__ . '/../vendor/autoload.php';

use PhpOffice\PhpSpreadsheet\Spreadsheet;
use PhpOffice\PhpSpreadsheet\Writer\Xlsx;

session_start();
include 'connection.php';

// Get student ID from session
$student_id = $_SESSION['student_id'] ?? null;
$student_class = $_SESSION['student_class'] ?? null;

if (!$student_id || !$student_class) {
    echo "No data available for download.";
    exit();
}

// Fetch fresh student data from database
$sql = "SELECT * FROM student_data WHERE id = :id";
$stmt = $conn->prepare($sql);
$stmt->bindParam(':id', $student_id, PDO::PARAM_INT);
$stmt->execute();
$student_data = $stmt->fetch(PDO::FETCH_ASSOC);

// Determine table name based on student ID
if ($student_id == 1) {
    $table_name = 'ahmed';
} elseif ($student_id == 2) {
    $table_name = 'mohamed';
} else {
    $table_name = 'student_marks';
}

// Fetch ALL marks data from database
$sql = "SELECT * FROM $table_name";
$stmt = $db->prepare($sql);
$stmt->execute();
$student_marks = $stmt->fetchAll(PDO::FETCH_ASSOC);

// Calculate total marks
$total_marks = array_sum(array_column($student_marks, 'marks')) ?? 0;

try {
    // Create spreadsheet
    $spreadsheet = new Spreadsheet();
    $sheet = $spreadsheet->getActiveSheet();
    $sheet->setTitle('Student Results');

    // Set column widths
    $sheet->getColumnDimension('A')->setWidth(15);
    $sheet->getColumnDimension('B')->setWidth(30);
    $sheet->getColumnDimension('C')->setWidth(15);
    $sheet->getColumnDimension('D')->setWidth(15);

    // Title
    $sheet->setCellValue('A1', 'Student Result Report');
    $sheet->mergeCells('A1:D1');
    $sheet->getStyle('A1')->getFont()->setBold(true)->setSize(16);
    $sheet->getStyle('A1')->getAlignment()->setHorizontal('center');

    // Student info
    $row = 3;
    $sheet->setCellValue('A' . $row, 'Student Name:');
    $sheet->getStyle('A' . $row)->getFont()->setBold(true);
    $sheet->setCellValue('B' . $row, $student_data['student_name'] ?? 'N/A');
    
    $row++;
    $sheet->setCellValue('A' . $row, 'Roll Number:');
    $sheet->getStyle('A' . $row)->getFont()->setBold(true);
    $sheet->setCellValue('B' . $row, $student_data['roll_number'] ?? 'N/A');
    
    $row++;
    $sheet->setCellValue('A' . $row, 'Class:');
    $sheet->getStyle('A' . $row)->getFont()->setBold(true);
    $sheet->setCellValue('B' . $row, $student_data['class'] ?? 'N/A');

    // Headers
    $row = 7;
    $headers = ['ID', 'Subject', 'Marks', 'Percentage'];
    foreach ($headers as $col => $header) {
        $sheet->setCellValueByColumnAndRow($col + 1, $row, $header);
        $sheet->getStyle(chr(65 + $col) . $row)->getFont()->setBold(true);
        $sheet->getStyle(chr(65 + $col) . $row)->getFill()->setFillType('solid')->getStartColor()->setARGB('FFC0DCFF');
    }

    // Data rows
    $row = 8;
    foreach ($student_marks as $mark) {
        $sheet->setCellValueByColumnAndRow(1, $row, $mark['id']);
        $sheet->setCellValueByColumnAndRow(2, $row, $mark['subject']);
        $sheet->setCellValueByColumnAndRow(3, $row, $mark['marks']);
        $percentage = isset($mark['percentage']) ? $mark['percentage'] : (isset($mark['percntage']) ? $mark['percntage'] : '0');
        $sheet->setCellValueByColumnAndRow(4, $row, $percentage);
        $row++;
    }

    // Total row
    $sheet->setCellValueByColumnAndRow(1, $row, 'Total');
    $sheet->mergeCells('A' . $row . ':C' . $row);
    $sheet->getStyle('A' . $row . ':D' . $row)->getFont()->setBold(true);
    $sheet->getStyle('A' . $row . ':D' . $row)->getFill()->setFillType('solid')->getStartColor()->setARGB('FFE6E6E6');
    $sheet->setCellValueByColumnAndRow(4, $row, $total_marks . ' / 400');

    // Generate Excel file
    $writer = new Xlsx($spreadsheet);
    
    header('Content-Type: application/vnd.openxmlformats-officedocument.spreadsheetml.sheet');
    header('Content-Disposition: attachment; filename="result_' . time() . '.xlsx"');
    header('Cache-Control: no-cache, no-store, must-revalidate');
    header('Pragma: no-cache');
    header('Expires: 0');

    $writer->save('php://output');
    exit();

} catch (Exception $e) {
    echo "Error generating file: " . $e->getMessage();
    exit();
}