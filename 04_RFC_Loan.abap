*&---------------------------------------------------------------------*
*& Function Group: ZKC_FG_LOAN
*& Description: Kütüphane Zimmet Yönetimi RFC Fonksiyonları
*&---------------------------------------------------------------------*

*&---------------------------------------------------------------------*
*& Function ZKC_RFC_LOAN_CREATE
*&---------------------------------------------------------------------*
*& Import: IS_LOAN TYPE ZKC_S_LOAN
*& Export: ES_LOAN TYPE ZKC_S_LOAN
*& Exceptions: ZCX_KC_EXCEPTION
*&---------------------------------------------------------------------*
FUNCTION zkc_rfc_loan_create.
*"----------------------------------------------------------------------
*"*"Local Interface:
*"  IMPORTING
*"     VALUE(IS_LOAN) TYPE ZKC_S_LOAN
*"  EXPORTING
*"     VALUE(ES_LOAN) TYPE ZKC_S_LOAN
*"  RAISING
*"     ZCX_KC_EXCEPTION
*"----------------------------------------------------------------------

  DATA: ls_member TYPE zkc_t_member,
        ls_book   TYPE zkc_t_book,
        ls_loan   TYPE zkc_t_loan.

  " Üye kontrolü ve aktiflik durumu
  SELECT SINGLE * FROM zkc_t_member
    INTO ls_member
    WHERE member_id = is_loan-member_id.

  IF sy-subrc <> 0.
    RAISE EXCEPTION TYPE zcx_kc_exception
      EXPORTING
        textid = zcx_kc_exception=>member_not_found.
  ENDIF.

  IF ls_member-status <> 'A'. " Aktif değilse
    RAISE EXCEPTION TYPE zcx_kc_exception
      EXPORTING
        textid = zcx_kc_exception=>member_not_active.
  ENDIF.

  " Kitap kontrolü ve uygunluk durumu
  SELECT SINGLE * FROM zkc_t_book
    INTO ls_book
    WHERE book_id = is_loan-book_id.

  IF sy-subrc <> 0.
    RAISE EXCEPTION TYPE zcx_kc_exception
      EXPORTING
        textid = zcx_kc_exception=>book_not_found.
  ENDIF.

  IF ls_book-status = 'L'. " Zaten ödünç verilmişse
    RAISE EXCEPTION TYPE zcx_kc_exception
      EXPORTING
        textid = zcx_kc_exception=>book_already_loaned.
  ENDIF.

  " Yeni zimmet kaydı oluşturma
  MOVE-CORRESPONDING is_loan TO ls_loan.
  
  " ID üretme (Örnek mantık)
  IF ls_loan-loan_id IS INITIAL.
    SELECT MAX( loan_id ) FROM zkc_t_loan INTO ls_loan-loan_id.
    ls_loan-loan_id = ls_loan-loan_id + 1.
  ENDIF.

  ls_loan-status = 'A'. " Aktif zimmet
  IF ls_loan-loan_date IS INITIAL.
    ls_loan-loan_date = sy-datum.
  ENDIF.

  INSERT zkc_t_loan FROM ls_loan.
  IF sy-subrc = 0.
    " Kitap durumunu 'L' (Loaned) olarak güncelle
    UPDATE zkc_t_book SET status = 'L' WHERE book_id = ls_book-book_id.
    COMMIT WORK AND WAIT.
    MOVE-CORRESPONDING ls_loan TO es_loan.
  ELSE.
    ROLLBACK WORK.
    RAISE EXCEPTION TYPE zcx_kc_exception
      EXPORTING
        textid = zcx_kc_exception=>db_error.
  ENDIF.

ENDFUNCTION.


*&---------------------------------------------------------------------*
*& Function ZKC_RFC_LOAN_GET
*&---------------------------------------------------------------------*
*& Import: IV_LOAN_ID
*& Export: ES_LOAN TYPE ZKC_S_LOAN
*& Exceptions: ZCX_KC_EXCEPTION
*&---------------------------------------------------------------------*
FUNCTION zkc_rfc_loan_get.
*"----------------------------------------------------------------------
*"*"Local Interface:
*"  IMPORTING
*"     VALUE(IV_LOAN_ID) TYPE ZKC_LOAN_ID
*"  EXPORTING
*"     VALUE(ES_LOAN) TYPE ZKC_S_LOAN
*"  RAISING
*"     ZCX_KC_EXCEPTION
*"----------------------------------------------------------------------

  DATA: ls_loan TYPE zkc_t_loan.

  " Zimmet kaydını veritabanından oku
  SELECT SINGLE * FROM zkc_t_loan
    INTO ls_loan
    WHERE loan_id = iv_loan_id.

  IF sy-subrc = 0.
    MOVE-CORRESPONDING ls_loan TO es_loan.
  ELSE.
    " Kayıt bulunamadı
    RAISE EXCEPTION TYPE zcx_kc_exception
      EXPORTING
        textid = zcx_kc_exception=>loan_not_found.
  ENDIF.

ENDFUNCTION.


*&---------------------------------------------------------------------*
*& Function ZKC_RFC_LOAN_GET_LIST
*&---------------------------------------------------------------------*
*& Import: IV_MEMBER_ID OPTIONAL, IV_STATUS OPTIONAL
*& Export: ET_LOAN TYPE ZKC_TT_LOAN
*&---------------------------------------------------------------------*
FUNCTION zkc_rfc_loan_get_list.
*"----------------------------------------------------------------------
*"*"Local Interface:
*"  IMPORTING
*"     VALUE(IV_MEMBER_ID) TYPE ZKC_MEMBER_ID OPTIONAL
*"     VALUE(IV_STATUS) TYPE ZKC_STATUS OPTIONAL
*"  EXPORTING
*"     VALUE(ET_LOAN) TYPE ZKC_TT_LOAN
*"----------------------------------------------------------------------

  DATA: lt_loan TYPE TABLE OF zkc_t_loan,
        ls_loan TYPE zkc_t_loan,
        ls_out  TYPE zkc_s_loan.

  CLEAR et_loan.

  " Filtrelere göre okuma işlemi
  IF iv_member_id IS NOT INITIAL AND iv_status IS NOT INITIAL.
    SELECT * FROM zkc_t_loan INTO TABLE lt_loan
      WHERE member_id = iv_member_id
        AND status    = iv_status.
  ELSEIF iv_member_id IS NOT INITIAL.
    SELECT * FROM zkc_t_loan INTO TABLE lt_loan
      WHERE member_id = iv_member_id.
  ELSEIF iv_status IS NOT INITIAL.
    SELECT * FROM zkc_t_loan INTO TABLE lt_loan
      WHERE status = iv_status.
  ELSE.
    SELECT * FROM zkc_t_loan INTO TABLE lt_loan.
  ENDIF.

  " Çıktı tablosunu doldur
  LOOP AT lt_loan INTO ls_loan.
    CLEAR ls_out.
    MOVE-CORRESPONDING ls_loan TO ls_out.
    APPEND ls_out TO et_loan.
  ENDLOOP.

ENDFUNCTION.


*&---------------------------------------------------------------------*
*& Function ZKC_RFC_LOAN_UPDATE (İade İşlemi)
*&---------------------------------------------------------------------*
*& Import: IS_LOAN TYPE ZKC_S_LOAN
*& Export: ES_LOAN TYPE ZKC_S_LOAN
*& Exceptions: ZCX_KC_EXCEPTION
*&---------------------------------------------------------------------*
FUNCTION zkc_rfc_loan_update.
*"----------------------------------------------------------------------
*"*"Local Interface:
*"  IMPORTING
*"     VALUE(IS_LOAN) TYPE ZKC_S_LOAN
*"  EXPORTING
*"     VALUE(ES_LOAN) TYPE ZKC_S_LOAN
*"  RAISING
*"     ZCX_KC_EXCEPTION
*"----------------------------------------------------------------------

  DATA: ls_existing_loan TYPE zkc_t_loan.

  " Mevcut zimmet kaydını kontrol et
  SELECT SINGLE * FROM zkc_t_loan
    INTO ls_existing_loan
    WHERE loan_id = is_loan-loan_id.

  IF sy-subrc <> 0.
    RAISE EXCEPTION TYPE zcx_kc_exception
      EXPORTING
        textid = zcx_kc_exception=>loan_not_found.
  ENDIF.

  " Zaten iade edilmiş mi kontrolü
  IF ls_existing_loan-status = 'R'.
    RAISE EXCEPTION TYPE zcx_kc_exception
      EXPORTING
        textid = zcx_kc_exception=>loan_already_returned.
  ENDIF.

  " İade durumunu ayarla (Status = R, Dönüş tarihi = Bugün)
  ls_existing_loan-status = 'R'.
  ls_existing_loan-return_date = sy-datum.

  UPDATE zkc_t_loan FROM ls_existing_loan.
  IF sy-subrc = 0.
    " Kitap durumunu tekrar aktif ('A') yap
    UPDATE zkc_t_book SET status = 'A' WHERE book_id = ls_existing_loan-book_id.
    
    COMMIT WORK AND WAIT.
    MOVE-CORRESPONDING ls_existing_loan TO es_loan.
  ELSE.
    ROLLBACK WORK.
    RAISE EXCEPTION TYPE zcx_kc_exception
      EXPORTING
        textid = zcx_kc_exception=>db_error.
  ENDIF.

ENDFUNCTION.


*&---------------------------------------------------------------------*
*& Function ZKC_RFC_LOAN_DELETE
*&---------------------------------------------------------------------*
*& Import: IV_LOAN_ID
*& Export: ET_RETURN TYPE BAPIRET2_T
*&---------------------------------------------------------------------*
FUNCTION zkc_rfc_loan_delete.
*"----------------------------------------------------------------------
*"*"Local Interface:
*"  IMPORTING
*"     VALUE(IV_LOAN_ID) TYPE ZKC_LOAN_ID
*"  EXPORTING
*"     VALUE(ET_RETURN) TYPE BAPIRET2_T
*"----------------------------------------------------------------------

  DATA: ls_loan TYPE zkc_t_loan,
        ls_return TYPE bapiret2.

  CLEAR et_return.

  " Kaydı bul
  SELECT SINGLE * FROM zkc_t_loan INTO ls_loan
    WHERE loan_id = iv_loan_id.

  IF sy-subrc <> 0.
    ls_return-type = 'E'.
    ls_return-id   = 'ZLIB'.
    ls_return-number = '001'.
    ls_return-message = 'Zimmet kaydı bulunamadı.'.
    APPEND ls_return TO et_return.
    RETURN.
  ENDIF.

  " Silme işlemi
  DELETE FROM zkc_t_loan WHERE loan_id = iv_loan_id.
  
  IF sy-subrc = 0.
    " Eğer zimmet hala aktifse ve siliniyorsa, kitabı tekrar ulaşılabilir ('A') yap
    IF ls_loan-status = 'A'.
      UPDATE zkc_t_book SET status = 'A' WHERE book_id = ls_loan-book_id.
    ENDIF.
    
    COMMIT WORK AND WAIT.
    
    ls_return-type = 'S'.
    ls_return-id   = 'ZLIB'.
    ls_return-number = '000'.
    ls_return-message = 'Zimmet kaydı başarıyla silindi.'.
    APPEND ls_return TO et_return.
  ELSE.
    ROLLBACK WORK.
    
    ls_return-type = 'E'.
    ls_return-id   = 'ZLIB'.
    ls_return-number = '002'.
    ls_return-message = 'Silme işlemi sırasında hata oluştu.'.
    APPEND ls_return TO et_return.
  ENDIF.

ENDFUNCTION.
