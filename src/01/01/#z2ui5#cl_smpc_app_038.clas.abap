" @keywords messageview message sap.m showing connect messageitem
" @summary A sample showing how you can connect the MessageView with MessageManager.
" @origin sap.m.sample.MessageViewMessageManager - https://sdk.openui5.org/entity/sap.m.MessageView/sample/sap.m.sample.MessageViewMessageManager (evidence: live 2026-11-15 - part of a collective run)
CLASS /z2ui5/cl_smpc_app_038 DEFINITION PUBLIC.

  PUBLIC SECTION.
    INTERFACES /z2ui5/if_app.

    TYPES:
      BEGIN OF ty_s_message,
        type           TYPE string,
        message        TYPE string,
        additionaltext TYPE string,
        description    TYPE string,
      END OF ty_s_message.
    DATA t_messages TYPE STANDARD TABLE OF ty_s_message WITH EMPTY KEY.

  PROTECTED SECTION.
    DATA client TYPE REF TO /z2ui5/if_client.

    METHODS view_display.
    METHODS model_init.

  PRIVATE SECTION.
ENDCLASS.


CLASS /z2ui5/cl_smpc_app_038 IMPLEMENTATION.

  METHOD /z2ui5/if_app~main.

    me->client = client.
    IF client->check_on_init( ).
      model_init( ).
      view_display( ).
    ELSEIF client->check_on_navigated( ).
      view_display( ).
    ENDIF.

  ENDMETHOD.


  METHOD view_display.

    DATA(view) = /z2ui5/cl_ui5_view_builder=>factory( ).

    view->ele( n = `View` ns = `mvc`
        )->a( n = `height`    v = `100%`
        )->a( n = `xmlns`     v = `sap.m`
        )->a( n = `xmlns:mvc` v = `sap.ui.core.mvc`

        )->ele( `Page`
            )->a( n = `id`         v = `messageHandlingPage`
            )->a( n = `showHeader` v = `false`

            )->ele( `MessageView`
                )->a( n = `items` v = client->_bind( t_messages )

                )->tag( `MessageItem`
                    )->a( n = `type`        v = `{TYPE}`
                    )->a( n = `title`       v = `{MESSAGE}`
                    )->a( n = `subtitle`    v = `{ADDITIONALTEXT}`
                    )->a( n = `description` v = `{DESCRIPTION}` ).

    client->view_display( view->stringify( ) ).

  ENDMETHOD.


  METHOD model_init.

    " messages the original registers on the sap.ui.core.message.MessageManager
    t_messages = VALUE #(
      ( type           = `Error`
        message        = `Error message`
        additionaltext = `Example of additionalText`
        description    = `Example of description` )
      ( type           = `Information`
        message        = `Information message`
        additionaltext = `Example of additionalText`
        description    = `Example of description` )
      ( type           = `Success`
        message        = `Success message`
        additionaltext = `Example of additionalText`
        description    = `Example of description` )
      ( type           = `Warning`
        message        = `Warning message`
        additionaltext = `Example of additionalText`
        description    = `Example of description` ) ).

  ENDMETHOD.

ENDCLASS.
