*&---------------------------------------------------------------------*
*& ZCL_ZKC_LIBRARY_SRV_DPC_EXT — Güncel ve Hatasız Tüm 15 Metod
*&
*& SORUN: SEGW'nin ürettiği MPC yapıları (TS_MEMBER, TT_MEMBER vb.)
*&        ile SE11'deki DDIC yapıları (ZKC_S_MEMBER, ZKC_TT_MEMBER)
*&        arasında MANDT alanı farkı var.
*& ÇÖZÜM: Her metotta MOVE-CORRESPONDING ile ara dönüşüm yapılır.
*&        RFC'ler klasik exception kullandığı için TRY/CATCH değil,
*&        EXCEPTIONS + sy-subrc kontrolü yapılır.
*&---------------------------------------------------------------------*

*======================================================================*
* M E M B E R S E T
*======================================================================*

*----------------------------------------------------------------------*
* 1. MEMBERSET_GET_ENTITYSET
* GET /MemberSet
* GET /MemberSet?$filter=Status eq 'A'
*----------------------------------------------------------------------*
  METHOD memberset_get_entityset.

    DATA: lt_filter        TYPE /iwbep/t_mgw_select_option,
          ls_filter        TYPE /iwbep/s_mgw_select_option,
          ls_select_option TYPE /iwbep/s_cod_select_option,
          lv_status        TYPE c LENGTH 1,
          lt_member_rfc    TYPE zkc_tt_member,
          ls_member_rfc    TYPE zkc_s_member,
          ls_entity        LIKE LINE OF et_entityset.

    " 1. Filtre oku
    IF io_tech_request_context IS BOUND.
      lt_filter = io_tech_request_context->get_filter( )->get_filter_select_options( ).
      READ TABLE lt_filter WITH KEY property = 'Status' INTO ls_filter.
      IF sy-subrc = 0.
        READ TABLE ls_filter-select_options INTO ls_select_option INDEX 1.
        IF sy-subrc = 0.
          lv_status = ls_select_option-low.
        ENDIF.
      ENDIF.
    ENDIF.

    " 2. RFC Çağrısı (sonucu RFC tipindeki tabloya al)
    CALL FUNCTION 'ZKC_RFC_MEMBER_GET_LIST'
      EXPORTING
        iv_status = lv_status
      IMPORTING
        et_member = lt_member_rfc
      EXCEPTIONS
        OTHERS    = 1.

    IF sy-subrc <> 0.
      DATA(lo_msg) = mo_context->get_message_container( ).
      lo_msg->add_message_text_only(
        iv_msg_type = /iwbep/cl_cos_logger=>error
        iv_msg_text = CONV bapi_msg( sy-msgv1 )
      ).
      RAISE EXCEPTION TYPE /iwbep/cx_mgw_busi_exception
        EXPORTING message_container = lo_msg.
    ENDIF.

    " 3. RFC tipinden MPC tipine dönüştür
    LOOP AT lt_member_rfc INTO ls_member_rfc.
      CLEAR ls_entity.
      MOVE-CORRESPONDING ls_member_rfc TO ls_entity.
      APPEND ls_entity TO et_entityset.
    ENDLOOP.

  ENDMETHOD.


*----------------------------------------------------------------------*
* 2. MEMBERSET_GET_ENTITY
* GET /MemberSet('0000000001')
*----------------------------------------------------------------------*
  METHOD memberset_get_entity.

    DATA: ls_key        TYPE /iwbep/s_mgw_name_value_pair,
          lv_member_id  TYPE zkc_de_member_id,
          ls_member_rfc TYPE zkc_s_member,
          lv_msg_text   TYPE bapi_msg.

    READ TABLE it_key_tab WITH KEY name = 'MemberId' INTO ls_key.
    IF sy-subrc = 0.
      lv_member_id = ls_key-value.
    ENDIF.

    CALL FUNCTION 'ZKC_RFC_MEMBER_GET'
      EXPORTING
        iv_member_id = lv_member_id
      IMPORTING
        es_member    = ls_member_rfc
      EXCEPTIONS
        not_found    = 1
        error        = 2
        OTHERS       = 3.

    IF sy-subrc <> 0.
      lv_msg_text = sy-msgv1.
      IF lv_msg_text IS INITIAL.
        lv_msg_text = 'Üye bulunamadı.'.
      ENDIF.
      DATA(lo_msg) = mo_context->get_message_container( ).
      lo_msg->add_message_text_only(
        iv_msg_type = /iwbep/cl_cos_logger=>error
        iv_msg_text = lv_msg_text
      ).
      RAISE EXCEPTION TYPE /iwbep/cx_mgw_busi_exception
        EXPORTING message_container = lo_msg.
    ENDIF.

    MOVE-CORRESPONDING ls_member_rfc TO er_entity.

  ENDMETHOD.


*----------------------------------------------------------------------*
* 3. MEMBERSET_CREATE_ENTITY
* POST /MemberSet
*----------------------------------------------------------------------*
  METHOD memberset_create_entity.

    DATA: ls_member_rfc  TYPE zkc_s_member,
          ls_created_rfc TYPE zkc_s_member,
          lv_msg_text    TYPE bapi_msg.

    " OData verisini doğrudan er_entity yapısına oku
    io_data_provider->read_entry_data( IMPORTING es_data = er_entity ).

    " MPC -> RFC dönüşümü
    MOVE-CORRESPONDING er_entity TO ls_member_rfc.

    CALL FUNCTION 'ZKC_RFC_MEMBER_CREATE'
      EXPORTING
        is_member = ls_member_rfc
      IMPORTING
        es_member = ls_created_rfc
      EXCEPTIONS
        error     = 1
        OTHERS    = 2.

    IF sy-subrc <> 0.
      lv_msg_text = sy-msgv1.
      IF lv_msg_text IS INITIAL.
        lv_msg_text = 'Üye oluşturulurken hata oluştu.'.
      ENDIF.
      DATA(lo_msg) = mo_context->get_message_container( ).
      lo_msg->add_message_text_only(
        iv_msg_type = /iwbep/cl_cos_logger=>error
        iv_msg_text = lv_msg_text
      ).
      RAISE EXCEPTION TYPE /iwbep/cx_mgw_busi_exception
        EXPORTING message_container = lo_msg.
    ENDIF.

    " RFC -> MPC dönüşümü (yeni ID ve statü geri döner)
    MOVE-CORRESPONDING ls_created_rfc TO er_entity.

  ENDMETHOD.


*----------------------------------------------------------------------*
* 4. MEMBERSET_UPDATE_ENTITY
* PUT /MemberSet('0000000001')
*----------------------------------------------------------------------*
  METHOD memberset_update_entity.

    DATA: ls_key         TYPE /iwbep/s_mgw_name_value_pair,
          lv_member_id   TYPE zkc_de_member_id,
          ls_member_rfc  TYPE zkc_s_member,
          ls_updated_rfc TYPE zkc_s_member,
          lv_msg_text    TYPE bapi_msg.

    READ TABLE it_key_tab WITH KEY name = 'MemberId' INTO ls_key.
    IF sy-subrc = 0.
      lv_member_id = ls_key-value.
    ENDIF.

    io_data_provider->read_entry_data( IMPORTING es_data = er_entity ).
    MOVE-CORRESPONDING er_entity TO ls_member_rfc.
    ls_member_rfc-member_id = lv_member_id.

    CALL FUNCTION 'ZKC_RFC_MEMBER_UPDATE'
      EXPORTING
        is_member = ls_member_rfc
      IMPORTING
        es_member = ls_updated_rfc
      EXCEPTIONS
        not_found = 1
        error     = 2
        OTHERS    = 3.

    IF sy-subrc <> 0.
      lv_msg_text = sy-msgv1.
      IF lv_msg_text IS INITIAL.
        lv_msg_text = 'Üye güncellenirken hata oluştu.'.
      ENDIF.
      DATA(lo_msg) = mo_context->get_message_container( ).
      lo_msg->add_message_text_only(
        iv_msg_type = /iwbep/cl_cos_logger=>error
        iv_msg_text = lv_msg_text
      ).
      RAISE EXCEPTION TYPE /iwbep/cx_mgw_busi_exception
        EXPORTING message_container = lo_msg.
    ENDIF.

    MOVE-CORRESPONDING ls_updated_rfc TO er_entity.

  ENDMETHOD.


*----------------------------------------------------------------------*
* 5. MEMBERSET_DELETE_ENTITY
* DELETE /MemberSet('0000000001')
*----------------------------------------------------------------------*
  METHOD memberset_delete_entity.

    DATA: ls_key       TYPE /iwbep/s_mgw_name_value_pair,
          lv_member_id TYPE zkc_de_member_id,
          lv_msg_text  TYPE bapi_msg.

    READ TABLE it_key_tab WITH KEY name = 'MemberId' INTO ls_key.
    IF sy-subrc = 0.
      lv_member_id = ls_key-value.
    ENDIF.

    CALL FUNCTION 'ZKC_RFC_MEMBER_DELETE'
      EXPORTING
        iv_member_id = lv_member_id
      EXCEPTIONS
        not_found          = 1
        active_loan_exists = 2
        error              = 3
        OTHERS             = 4.

    IF sy-subrc <> 0.
      lv_msg_text = sy-msgv1.
      IF lv_msg_text IS INITIAL.
        lv_msg_text = 'Üye silinirken hata oluştu.'.
      ENDIF.
      DATA(lo_msg) = mo_context->get_message_container( ).
      lo_msg->add_message_text_only(
        iv_msg_type = /iwbep/cl_cos_logger=>error
        iv_msg_text = lv_msg_text
      ).
      RAISE EXCEPTION TYPE /iwbep/cx_mgw_busi_exception
        EXPORTING message_container = lo_msg.
    ENDIF.

  ENDMETHOD.


*======================================================================*
* B O O K S E T
*======================================================================*

*----------------------------------------------------------------------*
* 6. BOOKSET_GET_ENTITYSET
* GET /BookSet
* GET /BookSet?$filter=Status eq 'A'
*----------------------------------------------------------------------*
  METHOD bookset_get_entityset.

    DATA: lt_filter        TYPE /iwbep/t_mgw_select_option,
          ls_filter        TYPE /iwbep/s_mgw_select_option,
          ls_select_option TYPE /iwbep/s_cod_select_option,
          lv_status        TYPE c LENGTH 1,
          lt_book_rfc      TYPE zkc_tt_book,
          ls_book_rfc      TYPE zkc_s_book,
          ls_entity        LIKE LINE OF et_entityset.

    IF io_tech_request_context IS BOUND.
      lt_filter = io_tech_request_context->get_filter( )->get_filter_select_options( ).
      READ TABLE lt_filter WITH KEY property = 'Status' INTO ls_filter.
      IF sy-subrc = 0.
        READ TABLE ls_filter-select_options INTO ls_select_option INDEX 1.
        IF sy-subrc = 0.
          lv_status = ls_select_option-low.
        ENDIF.
      ENDIF.
    ENDIF.

    CALL FUNCTION 'ZKC_RFC_BOOK_GET_LIST'
      EXPORTING
        iv_status = lv_status
      IMPORTING
        et_book   = lt_book_rfc
      EXCEPTIONS
        OTHERS    = 1.

    IF sy-subrc <> 0.
      DATA(lo_msg) = mo_context->get_message_container( ).
      lo_msg->add_message_text_only(
        iv_msg_type = /iwbep/cl_cos_logger=>error
        iv_msg_text = CONV bapi_msg( sy-msgv1 )
      ).
      RAISE EXCEPTION TYPE /iwbep/cx_mgw_busi_exception
        EXPORTING message_container = lo_msg.
    ENDIF.

    LOOP AT lt_book_rfc INTO ls_book_rfc.
      CLEAR ls_entity.
      MOVE-CORRESPONDING ls_book_rfc TO ls_entity.
      APPEND ls_entity TO et_entityset.
    ENDLOOP.

  ENDMETHOD.


*----------------------------------------------------------------------*
* 7. BOOKSET_GET_ENTITY
* GET /BookSet('0000000001')
*----------------------------------------------------------------------*
  METHOD bookset_get_entity.

    DATA: ls_key      TYPE /iwbep/s_mgw_name_value_pair,
          lv_book_id  TYPE zkc_de_book_id,
          ls_book_rfc TYPE zkc_s_book,
          lv_msg_text TYPE bapi_msg.

    READ TABLE it_key_tab WITH KEY name = 'BookId' INTO ls_key.
    IF sy-subrc = 0.
      lv_book_id = ls_key-value.
    ENDIF.

    CALL FUNCTION 'ZKC_RFC_BOOK_GET'
      EXPORTING
        iv_book_id = lv_book_id
      IMPORTING
        es_book    = ls_book_rfc
      EXCEPTIONS
        not_found  = 1
        error      = 2
        OTHERS     = 3.

    IF sy-subrc <> 0.
      lv_msg_text = sy-msgv1.
      IF lv_msg_text IS INITIAL.
        lv_msg_text = 'Kitap bulunamadı.'.
      ENDIF.
      DATA(lo_msg) = mo_context->get_message_container( ).
      lo_msg->add_message_text_only(
        iv_msg_type = /iwbep/cl_cos_logger=>error
        iv_msg_text = lv_msg_text
      ).
      RAISE EXCEPTION TYPE /iwbep/cx_mgw_busi_exception
        EXPORTING message_container = lo_msg.
    ENDIF.

    MOVE-CORRESPONDING ls_book_rfc TO er_entity.

  ENDMETHOD.


*----------------------------------------------------------------------*
* 8. BOOKSET_CREATE_ENTITY
* POST /BookSet
*----------------------------------------------------------------------*
  METHOD bookset_create_entity.

    DATA: ls_book_rfc    TYPE zkc_s_book,
          ls_created_rfc TYPE zkc_s_book,
          lv_msg_text    TYPE bapi_msg.

    io_data_provider->read_entry_data( IMPORTING es_data = er_entity ).
    MOVE-CORRESPONDING er_entity TO ls_book_rfc.

    CALL FUNCTION 'ZKC_RFC_BOOK_CREATE'
      EXPORTING
        is_book = ls_book_rfc
      IMPORTING
        es_book = ls_created_rfc
      EXCEPTIONS
        error   = 1
        OTHERS  = 2.

    IF sy-subrc <> 0.
      lv_msg_text = sy-msgv1.
      IF lv_msg_text IS INITIAL.
        lv_msg_text = 'Kitap oluşturulurken hata oluştu.'.
      ENDIF.
      DATA(lo_msg) = mo_context->get_message_container( ).
      lo_msg->add_message_text_only(
        iv_msg_type = /iwbep/cl_cos_logger=>error
        iv_msg_text = lv_msg_text
      ).
      RAISE EXCEPTION TYPE /iwbep/cx_mgw_busi_exception
        EXPORTING message_container = lo_msg.
    ENDIF.

    MOVE-CORRESPONDING ls_created_rfc TO er_entity.

  ENDMETHOD.


*----------------------------------------------------------------------*
* 9. BOOKSET_UPDATE_ENTITY
* PUT /BookSet('0000000001')
*----------------------------------------------------------------------*
  METHOD bookset_update_entity.

    DATA: ls_key         TYPE /iwbep/s_mgw_name_value_pair,
          lv_book_id     TYPE zkc_de_book_id,
          ls_book_rfc    TYPE zkc_s_book,
          ls_updated_rfc TYPE zkc_s_book,
          lv_msg_text    TYPE bapi_msg.

    READ TABLE it_key_tab WITH KEY name = 'BookId' INTO ls_key.
    IF sy-subrc = 0.
      lv_book_id = ls_key-value.
    ENDIF.

    io_data_provider->read_entry_data( IMPORTING es_data = er_entity ).
    MOVE-CORRESPONDING er_entity TO ls_book_rfc.
    ls_book_rfc-book_id = lv_book_id.

    CALL FUNCTION 'ZKC_RFC_BOOK_UPDATE'
      EXPORTING
        is_book   = ls_book_rfc
      IMPORTING
        es_book   = ls_updated_rfc
      EXCEPTIONS
        not_found = 1
        error     = 2
        OTHERS    = 3.

    IF sy-subrc <> 0.
      lv_msg_text = sy-msgv1.
      IF lv_msg_text IS INITIAL.
        lv_msg_text = 'Kitap güncellenirken hata oluştu.'.
      ENDIF.
      DATA(lo_msg) = mo_context->get_message_container( ).
      lo_msg->add_message_text_only(
        iv_msg_type = /iwbep/cl_cos_logger=>error
        iv_msg_text = lv_msg_text
      ).
      RAISE EXCEPTION TYPE /iwbep/cx_mgw_busi_exception
        EXPORTING message_container = lo_msg.
    ENDIF.

    MOVE-CORRESPONDING ls_updated_rfc TO er_entity.

  ENDMETHOD.


*----------------------------------------------------------------------*
* 10. BOOKSET_DELETE_ENTITY
* DELETE /BookSet('0000000001')
*----------------------------------------------------------------------*
  METHOD bookset_delete_entity.

    DATA: ls_key      TYPE /iwbep/s_mgw_name_value_pair,
          lv_book_id  TYPE zkc_de_book_id,
          lv_msg_text TYPE bapi_msg.

    READ TABLE it_key_tab WITH KEY name = 'BookId' INTO ls_key.
    IF sy-subrc = 0.
      lv_book_id = ls_key-value.
    ENDIF.

    CALL FUNCTION 'ZKC_RFC_BOOK_DELETE'
      EXPORTING
        iv_book_id    = lv_book_id
      EXCEPTIONS
        not_found     = 1
        book_is_loaned = 2
        error         = 3
        OTHERS        = 4.

    IF sy-subrc <> 0.
      lv_msg_text = sy-msgv1.
      IF lv_msg_text IS INITIAL.
        lv_msg_text = 'Kitap silinirken hata oluştu.'.
      ENDIF.
      DATA(lo_msg) = mo_context->get_message_container( ).
      lo_msg->add_message_text_only(
        iv_msg_type = /iwbep/cl_cos_logger=>error
        iv_msg_text = lv_msg_text
      ).
      RAISE EXCEPTION TYPE /iwbep/cx_mgw_busi_exception
        EXPORTING message_container = lo_msg.
    ENDIF.

  ENDMETHOD.


*======================================================================*
* L O A N S E T
*======================================================================*

*----------------------------------------------------------------------*
* 11. LOANSET_GET_ENTITYSET
* GET /LoanSet
* GET /LoanSet?$filter=MemberId eq '0000000001'
* GET /LoanSet?$filter=Status eq 'A'
*----------------------------------------------------------------------*
  METHOD loanset_get_entityset.

    DATA: lt_filter        TYPE /iwbep/t_mgw_select_option,
          ls_filter        TYPE /iwbep/s_mgw_select_option,
          ls_select_option TYPE /iwbep/s_cod_select_option,
          lv_member_id     TYPE zkc_de_member_id,
          lv_status        TYPE c LENGTH 1,
          lt_loan_rfc      TYPE zkc_tt_loan,
          ls_loan_rfc      TYPE zkc_s_loan,
          ls_entity        LIKE LINE OF et_entityset.

    IF io_tech_request_context IS BOUND.
      lt_filter = io_tech_request_context->get_filter( )->get_filter_select_options( ).

      " MemberId filtresi
      READ TABLE lt_filter WITH KEY property = 'MemberId' INTO ls_filter.
      IF sy-subrc = 0.
        READ TABLE ls_filter-select_options INTO ls_select_option INDEX 1.
        IF sy-subrc = 0.
          lv_member_id = ls_select_option-low.
        ENDIF.
      ENDIF.

      " Status filtresi
      READ TABLE lt_filter WITH KEY property = 'Status' INTO ls_filter.
      IF sy-subrc = 0.
        READ TABLE ls_filter-select_options INTO ls_select_option INDEX 1.
        IF sy-subrc = 0.
          lv_status = ls_select_option-low.
        ENDIF.
      ENDIF.
    ENDIF.

    CALL FUNCTION 'ZKC_RFC_LOAN_GET_LIST'
      EXPORTING
        iv_member_id = lv_member_id
        iv_status    = lv_status
      IMPORTING
        et_loan      = lt_loan_rfc
      EXCEPTIONS
        OTHERS       = 1.

    IF sy-subrc <> 0.
      DATA(lo_msg) = mo_context->get_message_container( ).
      lo_msg->add_message_text_only(
        iv_msg_type = /iwbep/cl_cos_logger=>error
        iv_msg_text = CONV bapi_msg( sy-msgv1 )
      ).
      RAISE EXCEPTION TYPE /iwbep/cx_mgw_busi_exception
        EXPORTING message_container = lo_msg.
    ENDIF.

    LOOP AT lt_loan_rfc INTO ls_loan_rfc.
      CLEAR ls_entity.
      MOVE-CORRESPONDING ls_loan_rfc TO ls_entity.
      APPEND ls_entity TO et_entityset.
    ENDLOOP.

  ENDMETHOD.


*----------------------------------------------------------------------*
* 12. LOANSET_GET_ENTITY
* GET /LoanSet('0000000001')
*----------------------------------------------------------------------*
  METHOD loanset_get_entity.

    DATA: ls_key      TYPE /iwbep/s_mgw_name_value_pair,
          lv_loan_id  TYPE zkc_de_loan_id,
          ls_loan_rfc TYPE zkc_s_loan,
          lv_msg_text TYPE bapi_msg.

    READ TABLE it_key_tab WITH KEY name = 'LoanId' INTO ls_key.
    IF sy-subrc = 0.
      lv_loan_id = ls_key-value.
    ENDIF.

    CALL FUNCTION 'ZKC_RFC_LOAN_GET'
      EXPORTING
        iv_loan_id = lv_loan_id
      IMPORTING
        es_loan    = ls_loan_rfc
      EXCEPTIONS
        not_found  = 1
        error      = 2
        OTHERS     = 3.

    IF sy-subrc <> 0.
      lv_msg_text = sy-msgv1.
      IF lv_msg_text IS INITIAL.
        lv_msg_text = 'Zimmet kaydı bulunamadı.'.
      ENDIF.
      DATA(lo_msg) = mo_context->get_message_container( ).
      lo_msg->add_message_text_only(
        iv_msg_type = /iwbep/cl_cos_logger=>error
        iv_msg_text = lv_msg_text
      ).
      RAISE EXCEPTION TYPE /iwbep/cx_mgw_busi_exception
        EXPORTING message_container = lo_msg.
    ENDIF.

    MOVE-CORRESPONDING ls_loan_rfc TO er_entity.

  ENDMETHOD.


*----------------------------------------------------------------------*
* 13. LOANSET_CREATE_ENTITY
* POST /LoanSet
*----------------------------------------------------------------------*
  METHOD loanset_create_entity.

    DATA: ls_loan_rfc    TYPE zkc_s_loan,
          ls_created_rfc TYPE zkc_s_loan,
          lv_msg_text    TYPE bapi_msg.

    io_data_provider->read_entry_data( IMPORTING es_data = er_entity ).
    MOVE-CORRESPONDING er_entity TO ls_loan_rfc.

    CALL FUNCTION 'ZKC_RFC_LOAN_CREATE'
      EXPORTING
        is_loan            = ls_loan_rfc
      IMPORTING
        es_loan            = ls_created_rfc
      EXCEPTIONS
        member_not_found   = 1
        member_inactive    = 2
        book_not_found     = 3
        book_already_loaned = 4
        error              = 5
        OTHERS             = 6.

    IF sy-subrc <> 0.
      lv_msg_text = sy-msgv1.
      IF lv_msg_text IS INITIAL.
        lv_msg_text = 'Zimmet oluşturulurken hata oluştu.'.
      ENDIF.
      DATA(lo_msg) = mo_context->get_message_container( ).
      lo_msg->add_message_text_only(
        iv_msg_type = /iwbep/cl_cos_logger=>error
        iv_msg_text = lv_msg_text
      ).
      RAISE EXCEPTION TYPE /iwbep/cx_mgw_busi_exception
        EXPORTING message_container = lo_msg.
    ENDIF.

    MOVE-CORRESPONDING ls_created_rfc TO er_entity.

  ENDMETHOD.


*----------------------------------------------------------------------*
* 14. LOANSET_UPDATE_ENTITY (İade İşlemi)
* PUT /LoanSet('0000000001')
*----------------------------------------------------------------------*
  METHOD loanset_update_entity.

    DATA: ls_key         TYPE /iwbep/s_mgw_name_value_pair,
          lv_loan_id     TYPE zkc_de_loan_id,
          ls_loan_rfc    TYPE zkc_s_loan,
          ls_updated_rfc TYPE zkc_s_loan,
          lv_msg_text    TYPE bapi_msg.

    READ TABLE it_key_tab WITH KEY name = 'LoanId' INTO ls_key.
    IF sy-subrc = 0.
      lv_loan_id = ls_key-value.
    ENDIF.

    io_data_provider->read_entry_data( IMPORTING es_data = er_entity ).
    MOVE-CORRESPONDING er_entity TO ls_loan_rfc.
    ls_loan_rfc-loan_id = lv_loan_id.

    CALL FUNCTION 'ZKC_RFC_LOAN_UPDATE'
      EXPORTING
        is_loan          = ls_loan_rfc
      IMPORTING
        es_loan          = ls_updated_rfc
      EXCEPTIONS
        not_found        = 1
        already_returned = 2
        error            = 3
        OTHERS           = 4.

    IF sy-subrc <> 0.
      lv_msg_text = sy-msgv1.
      IF lv_msg_text IS INITIAL.
        lv_msg_text = 'İade işlemi sırasında hata oluştu.'.
      ENDIF.
      DATA(lo_msg) = mo_context->get_message_container( ).
      lo_msg->add_message_text_only(
        iv_msg_type = /iwbep/cl_cos_logger=>error
        iv_msg_text = lv_msg_text
      ).
      RAISE EXCEPTION TYPE /iwbep/cx_mgw_busi_exception
        EXPORTING message_container = lo_msg.
    ENDIF.

    MOVE-CORRESPONDING ls_updated_rfc TO er_entity.

  ENDMETHOD.


*----------------------------------------------------------------------*
* 15. LOANSET_DELETE_ENTITY
* DELETE /LoanSet('0000000001')
*----------------------------------------------------------------------*
  METHOD loanset_delete_entity.

    DATA: ls_key      TYPE /iwbep/s_mgw_name_value_pair,
          lv_loan_id  TYPE zkc_de_loan_id,
          lv_msg_text TYPE bapi_msg.

    READ TABLE it_key_tab WITH KEY name = 'LoanId' INTO ls_key.
    IF sy-subrc = 0.
      lv_loan_id = ls_key-value.
    ENDIF.

    CALL FUNCTION 'ZKC_RFC_LOAN_DELETE'
      EXPORTING
        iv_loan_id = lv_loan_id
      EXCEPTIONS
        not_found  = 1
        error      = 2
        OTHERS     = 3.

    IF sy-subrc <> 0.
      lv_msg_text = sy-msgv1.
      IF lv_msg_text IS INITIAL.
        lv_msg_text = 'Zimmet silinirken hata oluştu.'.
      ENDIF.
      DATA(lo_msg) = mo_context->get_message_container( ).
      lo_msg->add_message_text_only(
        iv_msg_type = /iwbep/cl_cos_logger=>error
        iv_msg_text = lv_msg_text
      ).
      RAISE EXCEPTION TYPE /iwbep/cx_mgw_busi_exception
        EXPORTING message_container = lo_msg.
    ENDIF.

  ENDMETHOD.
